import Foundation
import SwiftUI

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
    private var dirFD: Int32 = -1
    private var dirSource: DispatchSourceFileSystemObject?
    private var tickTimer: Timer?
    private var autoSyncTimer: Timer?

    private static let launchAgentLabel = "com.local.agyquotabar"

    init() {
        let home = FileManager.default.homeDirectoryForCurrentUser
        self.cacheDir = home.appendingPathComponent(".cache/agy-quota", isDirectory: true)
        self.accountsFile = cacheDir.appendingPathComponent("accounts.json")

        try? FileManager.default.createDirectory(at: cacheDir, withIntermediateDirectories: true)
        self.launchAtLogin = Self.isLaunchAgentInstalled()

        reload()
        startWatchingDirectory()
        startTickTimer()
        restartAutoSyncTimer()

        // If cache is stale on launch and auto-sync is enabled, trigger a silent refresh
        if autoSyncInterval != .off {
            let lastUpdated = activeCard?.updatedAt ?? .distantPast
            if Date().timeIntervalSince(lastUpdated) >= autoSyncInterval.seconds {
                manualRefresh(silent: true)
            }
        }
    }

    deinit {
        dirSource?.cancel()
        tickTimer?.invalidate()
        autoSyncTimer?.invalidate()
    }

    var displayedCards: [AccountCardModel] {
        if hasLiveData {
            return cards
        }
        return useDemoWhenEmpty ? QuotaParser.demoCards(now: now) : []
    }

    var activeCard: AccountCardModel? {
        displayedCards.first(where: \.isActive) ?? displayedCards.first
    }

    func windowUsedFraction(for kind: QuotaWindowKind) -> Double? {
        guard let active = activeCard else { return nil }
        let matching = active.groups.flatMap(\.windows).filter { $0.kind == kind }
        guard !matching.isEmpty else { return nil }
        return matching.map(\.usedFraction).max()
    }

    func windowDisplayFraction(for kind: QuotaWindowKind) -> Double? {
        guard let used = windowUsedFraction(for: kind) else { return nil }
        return showRemaining ? max(0, min(1, 1.0 - used)) : used
    }

    var menuBarText: String {
        guard let active = activeCard, !active.groups.isEmpty else {
            return "—"
        }
        switch menuBarWindowMode {
        case .fiveHour:
            if let pct = active.percent(for: .fiveHour, showRemaining: showRemaining) {
                return "\(pct)%"
            }
        case .weekly:
            if let pct = active.percent(for: .weekly, showRemaining: showRemaining) {
                return "\(pct)%"
            }
        case .both:
            let p5 = active.percent(for: .fiveHour, showRemaining: showRemaining)
            let p7 = active.percent(for: .weekly, showRemaining: showRemaining)
            if let p5, let p7 {
                return "\(p5)% · \(p7)%"
            } else if let p5 {
                return "\(p5)%"
            } else if let p7 {
                return "\(p7)%"
            }
        }
        // Fallback when requested bucket isn't present
        let pct = showRemaining
            ? Int((active.minRemainingFraction * 100).rounded())
            : Int((active.peakUsedFraction * 100).rounded())
        return "\(pct)%"
    }

    func reload() {
        now = Date()
        guard FileManager.default.fileExists(atPath: accountsFile.path),
              let data = try? Data(contentsOf: accountsFile),
              let decoded = try? JSONDecoder().decode(QuotaStoreFile.self, from: data),
              !decoded.accounts.isEmpty else {
            hasLiveData = false
            cards = []
            return
        }

        hasLiveData = true
        cards = QuotaParser.buildCards(from: decoded, now: now)
    }

    func manualRefresh(silent: Bool = false) {
        guard !isRefreshing else { return }
        isRefreshing = true
        if !silent {
            refreshError = nil
        }

        let scriptPath = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent(".gemini/antigravity-cli/refresh-quota.py").path

        Task.detached(priority: .userInitiated) {
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/usr/bin/python3")
            process.arguments = [scriptPath]

            let errPipe = Pipe()
            process.standardError = errPipe
            process.standardOutput = Pipe()

            var errorText: String? = nil
            do {
                try process.run()
                process.waitUntilExit()
                if process.terminationStatus != 0 {
                    let data = errPipe.fileHandleForReading.readDataToEndOfFile()
                    let msg = String(data: data, encoding: .utf8)?
                        .trimmingCharacters(in: .whitespacesAndNewlines)
                    errorText = (msg?.isEmpty == false) ? msg : "刷新失败"
                }
            } catch {
                errorText = "无法执行刷新脚本"
            }

            let finalError = errorText
            await MainActor.run { [weak self] in
                guard let self else { return }
                self.isRefreshing = false
                if !silent || finalError == nil {
                    self.refreshError = finalError
                }
                self.reload()
            }
        }
    }

    private func restartAutoSyncTimer() {
        autoSyncTimer?.invalidate()
        autoSyncTimer = nil

        let interval = autoSyncInterval
        guard interval != .off else { return }

        autoSyncTimer = Timer.scheduledTimer(withTimeInterval: interval.seconds, repeats: true) { [weak self] _ in
            Task { @MainActor in
                guard let self else { return }
                // Skip if cache was already updated very recently (e.g. by active agy CLI)
                if let last = self.activeCard?.updatedAt,
                   Date().timeIntervalSince(last) < 30 {
                    return
                }
                self.manualRefresh(silent: true)
            }
        }
    }

    private func startWatchingDirectory() {
        dirFD = open(cacheDir.path, O_EVTONLY)
        guard dirFD >= 0 else { return }

        let source = DispatchSource.makeFileSystemObjectSource(
            fileDescriptor: dirFD,
            eventMask: [.write, .rename, .delete, .extend],
            queue: DispatchQueue.global(qos: .utility)
        )
        source.setEventHandler { [weak self] in
            Task { @MainActor in
                self?.reload()
            }
        }
        let fdToClose = dirFD
        source.setCancelHandler {
            close(fdToClose)
        }
        source.resume()
        dirSource = source
    }

    private func startTickTimer() {
        tickTimer = Timer.scheduledTimer(withTimeInterval: 30, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.now = Date()
                // Fallback poll in case directory watcher missed anything
                self?.reload()
            }
        }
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
