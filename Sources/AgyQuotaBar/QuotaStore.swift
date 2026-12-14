import AppKit
import Foundation
import SwiftUI

enum MenuBarModelFilter: String, CaseIterable, Identifiable {
    case gemini
    case claudeGpt
    case auto

    var id: String { rawValue }

    var label: String {
        switch self {
        case .gemini: return "Gemini"
        case .claudeGpt: return "Claude/GPT"
        case .auto: return "自动最高"
        }
    }
}

enum MenuBarIconStyle: String, CaseIterable, Identifiable {
    case microBars
    case compactText

    var id: String { rawValue }

    var label: String {
        switch self {
        case .microBars: return "进度条"
        case .compactText: return "紧致小字"
        }
    }
}

enum AutoSyncInterval: Int, CaseIterable, Identifiable {
    case off = 0
    case min5 = 5
    case min15 = 15
    case min30 = 30

    var id: Int { rawValue }

    var label: String {
        switch self {
        case .off: return "关闭"
        case .min5: return "5 分"
        case .min15: return "15 分"
        case .min30: return "30 分"
        }
    }

    var seconds: TimeInterval { TimeInterval(rawValue * 60) }
}

enum MenuBarWindowMode: String, CaseIterable, Identifiable {
    case fiveHour
    case weekly
    case both

    var id: String { rawValue }

    var label: String {
        switch self {
        case .fiveHour: return "5 小时"
        case .weekly: return "1 周"
        case .both: return "双显"
        }
    }
}

@MainActor
final class QuotaStore: ObservableObject {
    @Published var cards: [AccountCardModel] = []
    @Published var codexCards: [AccountCardModel] = []
    @Published var now: Date = Date()
    @Published var hasLiveData: Bool = false
    @Published var showSettings: Bool = false
    @Published var isRefreshing: Bool = false
    @Published var refreshError: String? = nil

    @AppStorage("maskEmails") var maskEmails: Bool = true
    @AppStorage("showRemaining") var showRemaining: Bool = false
    @AppStorage("useDemoWhenEmpty") var useDemoWhenEmpty: Bool = true
    @AppStorage("launchAtLogin") var launchAtLogin: Bool = false
    @AppStorage("menuBarWindowMode") var menuBarWindowModeRaw: String = MenuBarWindowMode.both.rawValue
    @AppStorage("menuBarIconStyle") var menuBarIconStyleRaw: String = MenuBarIconStyle.microBars.rawValue
    @AppStorage("autoSyncMinutes") var autoSyncMinutesRaw: Int = AutoSyncInterval.min5.rawValue
    @AppStorage("popoverProvider") var popoverProviderRaw: String = QuotaProvider.antigravity.rawValue
    @AppStorage("menuBarProvider") var menuBarProviderRaw: String = QuotaProvider.antigravity.rawValue
    @AppStorage("menuBarModelFilter") var menuBarModelFilterRaw: String = MenuBarModelFilter.gemini.rawValue

    var popoverProvider: QuotaProvider {
        get { QuotaProvider(rawValue: popoverProviderRaw) ?? .antigravity }
        set { popoverProviderRaw = newValue.rawValue }
    }

    var menuBarProvider: QuotaProvider {
        get { QuotaProvider(rawValue: menuBarProviderRaw) ?? .antigravity }
        set { menuBarProviderRaw = newValue.rawValue }
    }

    var menuBarModelFilter: MenuBarModelFilter {
        get { MenuBarModelFilter(rawValue: menuBarModelFilterRaw) ?? .gemini }
        set { menuBarModelFilterRaw = newValue.rawValue }
    }

    var menuBarWindowMode: MenuBarWindowMode {
        get { MenuBarWindowMode(rawValue: menuBarWindowModeRaw) ?? .both }
        set { menuBarWindowModeRaw = newValue.rawValue }
    }

    var menuBarIconStyle: MenuBarIconStyle {
        get { MenuBarIconStyle(rawValue: menuBarIconStyleRaw) ?? .microBars }
        set { menuBarIconStyleRaw = newValue.rawValue }
    }

    var autoSyncInterval: AutoSyncInterval {
        get { AutoSyncInterval(rawValue: autoSyncMinutesRaw) ?? .min5 }
        set {
            autoSyncMinutesRaw = newValue.rawValue
            restartAutoSyncTimer()
        }
    }

    private let cacheDir: URL
    private let accountsFile: URL
    private let codexFile: URL
    private var dirFD: Int32 = -1
    private var dirSource: DispatchSourceFileSystemObject?
    private var debounceWorkItem: DispatchWorkItem?
    private let watchQueue = DispatchQueue(label: "com.local.agyquotabar.watch", qos: .utility)

    private var tickTimer: Timer?
    private var autoSyncTimer: Timer?
    private var isPopoverVisible: Bool = false
    private var isSystemAsleep: Bool = false
    private var lastAccountsMtime: Date?
    private var lastCodexMtime: Date?
    private var workspaceObservers: [NSObjectProtocol] = []
    private var powerObserver: NSObjectProtocol?

    private static let launchAgentLabel = "com.local.agyquotabar"

    init() {
        let home = FileManager.default.homeDirectoryForCurrentUser
        self.cacheDir = home.appendingPathComponent(".cache/agy-quota", isDirectory: true)
        self.accountsFile = cacheDir.appendingPathComponent("accounts.json")
        self.codexFile = cacheDir.appendingPathComponent("codex.json")

        try? FileManager.default.createDirectory(at: cacheDir, withIntermediateDirectories: true)
        self.launchAtLogin = Self.isLaunchAgentInstalled()

        reload(force: true)
        startWatchingDirectory()
        observeSystemPowerAndSleep()
        restartAutoSyncTimer()

        // On launch: Codex is cheap (~1s), always sync it; agy only when stale.
        if autoSyncInterval != .off {
            let lastUpdated = agyActiveCard?.updatedAt ?? .distantPast
            let agyStale = Date().timeIntervalSince(lastUpdated) >= autoSyncInterval.seconds
            manualRefresh(silent: true, includeAgy: agyStale)
        } else {
            manualRefresh(silent: true, includeAgy: false)
        }
    }

    deinit {
        dirSource?.cancel()
        debounceWorkItem?.cancel()
        tickTimer?.invalidate()
        autoSyncTimer?.invalidate()
        let wsCenter = NSWorkspace.shared.notificationCenter
        for obs in workspaceObservers { wsCenter.removeObserver(obs) }
        if let powerObserver { NotificationCenter.default.removeObserver(powerObserver) }
    }

    func setPopoverVisible(_ visible: Bool) {
        isPopoverVisible = visible
        if visible {
            now = Date()
            reload(force: false)
            startTickTimer()
        } else {
            tickTimer?.invalidate()
            tickTimer = nil
        }
    }

    private var agyDisplayedCards: [AccountCardModel] {
        if hasLiveData {
            return cards
        }
        return useDemoWhenEmpty ? QuotaParser.demoCards(now: now) : []
    }

    private var agyActiveCard: AccountCardModel? {
        agyDisplayedCards.first(where: \.isActive) ?? agyDisplayedCards.first
    }

    func cards(for provider: QuotaProvider) -> [AccountCardModel] {
        switch provider {
        case .antigravity: return agyDisplayedCards
        case .codex: return codexCards
        }
    }

    /// Cards shown in the popover for the currently selected tab.
    var displayedCards: [AccountCardModel] {
        cards(for: popoverProvider)
    }

    /// Whether the popover is showing preview data instead of live data.
    var isShowingPreview: Bool {
        popoverProvider == .antigravity && !hasLiveData
    }

    /// Active card for the menu bar icon (follows the 菜单栏来源 setting).
    var activeCard: AccountCardModel? {
        let list = cards(for: menuBarProvider)
        return list.first(where: \.isActive) ?? list.first
    }

    /// Resolves a single model group for the menu bar so 5h and 7d always come from the same model.
    var selectedMenuBarGroup: QuotaGroupItem? {
        guard let active = activeCard, !active.groups.isEmpty else { return nil }
        if menuBarProvider == .codex {
            return active.groups.first
        }
        switch menuBarModelFilter {
        case .gemini:
            return active.groups.first(where: { $0.id == "gemini" }) ?? active.groups.first
        case .claudeGpt:
            return active.groups.first(where: { $0.id == "claude_gpt" }) ?? active.groups.first
        case .auto:
            return active.groups.max { lhs, rhs in
                let lMax = lhs.windows.map(\.usedFraction).max() ?? 0
                let rMax = rhs.windows.map(\.usedFraction).max() ?? 0
                return lMax < rMax
            } ?? active.groups.first
        }
    }

    func windowUsedFraction(for kind: QuotaWindowKind) -> Double? {
        guard let group = selectedMenuBarGroup else { return nil }
        let matching = group.windows.filter { $0.kind == kind }
        guard !matching.isEmpty else { return nil }
        return matching.map(\.usedFraction).max()
    }

    func windowDisplayFraction(for kind: QuotaWindowKind) -> Double? {
        guard let used = windowUsedFraction(for: kind) else { return nil }
        return showRemaining ? max(0, min(1, 1.0 - used)) : used
    }

    func menuBarPercent(for kind: QuotaWindowKind) -> Int? {
        guard let frac = windowDisplayFraction(for: kind) else { return nil }
        return Int((frac * 100.0).rounded())
    }

    var menuBarText: String {
        guard let group = selectedMenuBarGroup, !group.windows.isEmpty else {
            return "—"
        }
        switch menuBarWindowMode {
        case .fiveHour:
            if let pct = menuBarPercent(for: .fiveHour) {
                return "\(pct)%"
            }
        case .weekly:
            if let pct = menuBarPercent(for: .weekly) {
                return "\(pct)%"
            }
        case .both:
            let p5 = menuBarPercent(for: .fiveHour)
            let p7 = menuBarPercent(for: .weekly)
            if let p5, let p7 {
                return "\(p5)% · \(p7)%"
            } else if let p5 {
                return "\(p5)%"
            } else if let p7 {
                return "\(p7)%"
            }
        }
        let maxUsed = group.windows.map(\.usedFraction).max() ?? 0
        let pct = showRemaining
            ? Int(((1.0 - maxUsed) * 100).rounded())
            : Int((maxUsed * 100).rounded())
        return "\(pct)%"
    }

    func reload(force: Bool = false) {
        let accURL = accountsFile
        let cdxURL = codexFile
        let prevAccMtime = lastAccountsMtime
        let prevCdxMtime = lastCodexMtime

        watchQueue.async { [weak self] in
            let fm = FileManager.default
            let curAccMtime = (try? fm.attributesOfItem(atPath: accURL.path)[.modificationDate]) as? Date
            let curCdxMtime = (try? fm.attributesOfItem(atPath: cdxURL.path)[.modificationDate]) as? Date

            let accChanged = force || (curAccMtime != prevAccMtime)
            let cdxChanged = force || (curCdxMtime != prevCdxMtime)
            guard accChanged || cdxChanged else { return }

            let nowSnapshot = Date()

            var newAgyCards: [AccountCardModel]? = nil
            var newHasLive: Bool? = nil
            if accChanged {
                if fm.fileExists(atPath: accURL.path),
                   let data = try? Data(contentsOf: accURL),
                   let decoded = try? JSONDecoder().decode(QuotaStoreFile.self, from: data),
                   !decoded.accounts.isEmpty {
                    newHasLive = true
                    newAgyCards = QuotaParser.buildCards(from: decoded, now: nowSnapshot)
                } else {
                    newHasLive = false
                    newAgyCards = []
                }
            }

            var newCodexCards: [AccountCardModel]? = nil
            if cdxChanged {
                if fm.fileExists(atPath: cdxURL.path),
                   let data = try? Data(contentsOf: cdxURL),
                   let decoded = try? JSONDecoder().decode(CodexQuotaFile.self, from: data),
                   let card = CodexParser.buildCard(from: decoded) {
                    newCodexCards = [card]
                } else {
                    newCodexCards = []
                }
            }

            Task { @MainActor [weak self] in
                guard let self else { return }
                self.lastAccountsMtime = curAccMtime
                self.lastCodexMtime = curCdxMtime
                if let newAgyCards, let newHasLive {
                    if self.hasLiveData != newHasLive { self.hasLiveData = newHasLive }
                    if self.cards != newAgyCards { self.cards = newAgyCards }
                }
                if let newCodexCards, self.codexCards != newCodexCards {
                    self.codexCards = newCodexCards
                }
                if self.isPopoverVisible {
                    self.now = nowSnapshot
                }
            }
        }
    }

    private var agyScriptPath: String {
        if let bundled = Bundle.main.path(forResource: "refresh-quota", ofType: "py") {
            return bundled
        }
        return FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent(".gemini/antigravity-cli/refresh-quota.py").path
    }

    private var codexScriptPath: String? {
        Bundle.main.path(forResource: "refresh-codex-quota", ofType: "py")
    }

    func manualRefresh(silent: Bool = false, includeAgy: Bool = true) {
        guard !isRefreshing else { return }
        isRefreshing = true
        if !silent {
            refreshError = nil
        }

        var scripts: [String] = []
        if includeAgy { scripts.append(agyScriptPath) }
        if let codex = codexScriptPath { scripts.append(codex) }

        Task.detached(priority: .utility) {
            let errors: [String] = await withTaskGroup(of: String?.self) { group in
                for script in scripts {
                    group.addTask { await Self.runScriptAsync(script) }
                }
                var collected: [String] = []
                for await err in group {
                    if let err { collected.append(err) }
                }
                return collected
            }

            let finalError: String? = errors.isEmpty ? nil : errors.joined(separator: "；")
            await MainActor.run { [weak self] in
                guard let self else { return }
                self.isRefreshing = false
                if !silent || finalError == nil {
                    self.refreshError = finalError
                }
                self.reload(force: false)
            }
        }
    }

    /// Runs a Python refresher without blocking Swift Concurrency's cooperative thread pool.
    nonisolated private static func runScriptAsync(_ path: String) async -> String? {
        await withCheckedContinuation { continuation in
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/usr/bin/python3")
            process.arguments = [path]

            let errPipe = Pipe()
            process.standardError = errPipe
            process.standardOutput = Pipe()

            process.terminationHandler = { proc in
                if proc.terminationStatus != 0 {
                    let data = errPipe.fileHandleForReading.readDataToEndOfFile()
                    let msg = String(data: data, encoding: .utf8)?
                        .trimmingCharacters(in: .whitespacesAndNewlines)
                    continuation.resume(returning: (msg?.isEmpty == false) ? msg : "刷新失败")
                } else {
                    continuation.resume(returning: nil)
                }
            }

            do {
                try process.run()
            } catch {
                process.terminationHandler = nil
                continuation.resume(returning: "无法执行刷新脚本")
            }
        }
    }

    private func effectiveAutoSyncSeconds() -> TimeInterval? {
        let base = autoSyncInterval
        guard base != .off, !isSystemAsleep else { return nil }
        // In macOS Low Power Mode, throttle background sync to at least 30 minutes
        if ProcessInfo.processInfo.isLowPowerModeEnabled {
            return max(base.seconds, AutoSyncInterval.min30.seconds)
        }
        return base.seconds
    }

    private func restartAutoSyncTimer() {
        autoSyncTimer?.invalidate()
        autoSyncTimer = nil

        guard let seconds = effectiveAutoSyncSeconds() else { return }

        let timer = Timer.scheduledTimer(withTimeInterval: seconds, repeats: true) { [weak self] _ in
            Task { @MainActor in
                guard let self, !self.isSystemAsleep else { return }
                var includeAgy = true
                if let last = self.agyActiveCard?.updatedAt,
                   Date().timeIntervalSince(last) < 30 {
                    includeAgy = false
                }
                self.manualRefresh(silent: true, includeAgy: includeAgy)
            }
        }
        // Allow macOS Timer Coalescing to align wakeups and save battery
        timer.tolerance = min(60.0, seconds * 0.15)
        autoSyncTimer = timer
    }

    private func observeSystemPowerAndSleep() {
        let wsCenter = NSWorkspace.shared.notificationCenter
        let sleepNames: [NSNotification.Name] = [
            NSWorkspace.screensDidSleepNotification,
            NSWorkspace.willSleepNotification
        ]
        for name in sleepNames {
            let obs = wsCenter.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                Task { @MainActor in
                    self?.isSystemAsleep = true
                    self?.restartAutoSyncTimer()
                }
            }
            workspaceObservers.append(obs)
        }

        let wakeNames: [NSNotification.Name] = [
            NSWorkspace.screensDidWakeNotification,
            NSWorkspace.didWakeNotification
        ]
        for name in wakeNames {
            let obs = wsCenter.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                Task { @MainActor in
                    guard let self else { return }
                    self.isSystemAsleep = false
                    self.restartAutoSyncTimer()
                }
            }
            workspaceObservers.append(obs)
        }

        powerObserver = NotificationCenter.default.addObserver(
            forName: .NSProcessInfoPowerStateDidChange,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.restartAutoSyncTimer()
            }
        }
    }

    private func startWatchingDirectory() {
        dirFD = open(cacheDir.path, O_EVTONLY)
        guard dirFD >= 0 else { return }

        let source = DispatchSource.makeFileSystemObjectSource(
            fileDescriptor: dirFD,
            eventMask: [.write, .rename, .delete, .extend],
            queue: watchQueue
        )
        source.setEventHandler { [weak self] in
            guard let self else { return }
            self.debounceWorkItem?.cancel()
            let work = DispatchWorkItem { [weak self] in
                Task { @MainActor in
                    self?.reload(force: false)
                }
            }
            self.debounceWorkItem = work
            // Coalesce burst of temp-file + atomic rename events into a single reload
            self.watchQueue.asyncAfter(deadline: .now() + 0.2, execute: work)
        }
        let fdToClose = dirFD
        source.setCancelHandler {
            close(fdToClose)
        }
        source.resume()
        dirSource = source
    }

    private func startTickTimer() {
        tickTimer?.invalidate()
        let timer = Timer.scheduledTimer(withTimeInterval: 30, repeats: true) { [weak self] _ in
            Task { @MainActor in
                guard let self, self.isPopoverVisible else { return }
                self.now = Date()
            }
        }
        timer.tolerance = 5.0
        tickTimer = timer
    }

    // MARK: - LaunchAgent (works reliably for ad-hoc signed local .app bundles)

    private static var launchAgentURL: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/LaunchAgents/\(launchAgentLabel).plist")
    }

    private static func isLaunchAgentInstalled() -> Bool {
        FileManager.default.fileExists(atPath: launchAgentURL.path)
    }

    func setLaunchAtLogin(_ enabled: Bool) {
        launchAtLogin = enabled
        let plistURL = Self.launchAgentURL

        if !enabled {
            try? FileManager.default.removeItem(at: plistURL)
            return
        }

        let execPath = Bundle.main.executablePath ?? CommandLine.arguments[0]
        let plist: [String: Any] = [
            "Label": Self.launchAgentLabel,
            "ProgramArguments": [execPath],
            "RunAtLoad": true,
            "KeepAlive": false
        ]

        try? FileManager.default.createDirectory(
            at: plistURL.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        if let data = try? PropertyListSerialization.data(fromPropertyList: plist, format: .xml, options: 0) {
            try? data.write(to: plistURL, options: .atomic)
        }
    }
}
