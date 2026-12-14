import SwiftUI

// MARK: - Liquid Glass Theme

private enum GlassTheme {
    static let ringBlue = Color(red: 0.08, green: 0.50, blue: 0.99)
    static let ringMagenta = Color(red: 0.85, green: 0.19, blue: 0.54)
    static let ringPurple = Color(red: 0.65, green: 0.30, blue: 0.88)
    static let ringAmber = Color(red: 0.96, green: 0.58, blue: 0.08)
    static let ringGreen = Color(red: 0.14, green: 0.78, blue: 0.44)
    static let ringTeal = Color(red: 0.06, green: 0.68, blue: 0.56)
    static let dangerRed = Color(red: 0.92, green: 0.25, blue: 0.28)
    static let idleGray = Color(red: 0.58, green: 0.61, blue: 0.66)

    static let ringPalette: [Color] = [ringBlue, ringMagenta, ringAmber, ringGreen]

    static func cardFill(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color.white.opacity(0.09) : Color.white.opacity(0.84)
    }

    static func cardStroke(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color.white.opacity(0.16) : Color.white.opacity(0.95)
    }

    static func pillWell(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color.white.opacity(0.08) : Color(red: 0.84, green: 0.88, blue: 0.95).opacity(0.55)
    }

    static func pillWellStroke(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color.white.opacity(0.12) : Color.white.opacity(0.75)
    }

    static func metricTileFill(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color.white.opacity(0.07) : Color(red: 0.92, green: 0.93, blue: 0.96).opacity(0.85)
    }

    static func softShadow(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color.black.opacity(0.35) : Color(red: 0.22, green: 0.32, blue: 0.55).opacity(0.09)
    }
}

// MARK: - Ambient Liquid Glass Canvas

private struct LiquidGlassBackground: View {
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        ZStack {
            if scheme == .dark {
                Color(red: 0.09, green: 0.10, blue: 0.14)
                RadialGradient(
                    colors: [Color(red: 0.16, green: 0.32, blue: 0.65).opacity(0.35), .clear],
                    center: .topLeading,
                    startRadius: 20,
                    endRadius: 340
                )
                RadialGradient(
                    colors: [Color(red: 0.45, green: 0.18, blue: 0.52).opacity(0.28), .clear],
                    center: .bottomTrailing,
                    startRadius: 20,
                    endRadius: 320
                )
            } else {
                LinearGradient(
                    colors: [
                        Color(red: 0.90, green: 0.94, blue: 0.99),
                        Color(red: 0.94, green: 0.95, blue: 0.99),
                        Color(red: 0.96, green: 0.93, blue: 0.97)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                RadialGradient(
                    colors: [Color(red: 0.68, green: 0.84, blue: 1.0).opacity(0.45), .clear],
                    center: .topLeading,
                    startRadius: 10,
                    endRadius: 300
                )
                RadialGradient(
                    colors: [Color(red: 0.96, green: 0.78, blue: 0.94).opacity(0.42), .clear],
                    center: .bottomTrailing,
                    startRadius: 10,
                    endRadius: 320
                )
            }
            Rectangle().fill(.ultraThinMaterial).opacity(scheme == .dark ? 0.45 : 0.35)
        }
    }
}

// MARK: - Main Popover View

struct QuotaPopoverView: View {
    @ObservedObject var store: QuotaStore
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        VStack(spacing: 12) {
            GlassTopHeader(store: store)
            GlassNavTabs(store: store)

            if store.showSettings {
                GlassSettingsCard(store: store)
            } else {
                contentBody
            }

            GlassBottomDock(store: store)
        }
        .padding(14)
        .frame(width: 422)
        .fixedSize(horizontal: false, vertical: true)
        .background(LiquidGlassBackground())
        .onAppear { store.setPopoverVisible(true) }
        .onDisappear { store.setPopoverVisible(false) }
    }

    @ViewBuilder
    private var contentBody: some View {
        let cards = store.displayedCards
        if cards.isEmpty {
            if store.popoverProvider == .codex {
                CodexEmptyStateView(store: store)
            } else {
                EmptyStateCardView(store: store)
            }
        } else {
            VStack(spacing: 12) {
                if let err = store.refreshError {
                    GlassNoticeBanner(icon: "exclamationmark.triangle.fill", tint: GlassTheme.ringAmber, text: err)
                }
                if store.isShowingPreview {
                    GlassNoticeBanner(icon: "sparkles", tint: GlassTheme.ringBlue, text: "预览模式 · 运行一次 agy 或点击右上角刷新同步真实额度")
                }

                ForEach(cards) { card in
                    ForEach(card.groups) { group in
                        GlassGroupDetailCard(
                            group: group,
                            provider: store.popoverProvider,
                            now: store.now,
                            showRemaining: store.showRemaining
                        )
                    }
                }
            }
        }
    }
}

// MARK: - Top Header (App Icon + Title + Live Status Pill + Micro Glass Buttons)

private struct GlassTopHeader: View {
    @ObservedObject var store: QuotaStore
    @Environment(\.colorScheme) private var scheme

    private var currentCard: AccountCardModel? {
        store.displayedCards.first(where: \.isActive) ?? store.displayedCards.first
    }

    var body: some View {
        HStack(spacing: 10) {
            // Squircle white tile with current provider logo
            ZStack {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(GlassTheme.cardFill(scheme))
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .stroke(GlassTheme.cardStroke(scheme), lineWidth: 1)
                    )
                    .shadow(color: GlassTheme.softShadow(scheme), radius: 5, y: 2)
                ProviderLogo(provider: store.popoverProvider, size: 17)
            }
            .frame(width: 34, height: 34)

            VStack(alignment: .leading, spacing: 1.5) {
                Text("AgyQuota")
                    .font(.system(size: 14.5, weight: .bold))
                    .foregroundStyle(.primary)

                if let card = currentCard {
                    Button {
                        store.maskEmails.toggle()
                    } label: {
                        Text("\(card.maskedEmail(store.maskEmails)) · \(card.planTitle)")
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                    .buttonStyle(.plain)
                    .help("点击切换邮箱脱敏显示")
                } else {
                    Text(store.popoverProvider.label)
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }
            }

            Spacer(minLength: 4)

            // Status pill (like "● 10 ms")
            HStack(spacing: 5) {
                if store.isRefreshing {
                    ProgressView()
                        .controlSize(.small)
                        .scaleEffect(0.6)
                        .frame(width: 10, height: 10)
                    Text("同步中")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.primary)
                } else {
                    Circle()
                        .fill(GlassTheme.ringGreen)
                        .frame(width: 7, height: 7)
                        .shadow(color: GlassTheme.ringGreen.opacity(0.55), radius: 3)
                    Text(shortSyncLabel)
                        .font(.system(size: 11, weight: .semibold).monospacedDigit())
                        .foregroundStyle(.primary)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(
                Capsule()
                    .fill(GlassTheme.cardFill(scheme))
                    .overlay(Capsule().stroke(GlassTheme.cardStroke(scheme), lineWidth: 1))
                    .shadow(color: GlassTheme.softShadow(scheme), radius: 5, y: 2)
            )

            // Round glass icon buttons
            Button {
                store.maskEmails.toggle()
            } label: {
                Image(systemName: store.maskEmails ? "eye.slash" : "eye")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.primary.opacity(0.75))
                    .frame(width: 28, height: 28)
                    .background(
                        Circle()
                            .fill(GlassTheme.cardFill(scheme))
                            .overlay(Circle().stroke(GlassTheme.cardStroke(scheme), lineWidth: 1))
                            .shadow(color: GlassTheme.softShadow(scheme), radius: 4, y: 2)
                    )
            }
            .buttonStyle(.plain)
            .help(store.maskEmails ? "显示完整邮箱" : "隐藏邮箱")

            Button {
                store.manualRefresh()
            } label: {
                Image(systemName: "arrow.clockwise")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.primary.opacity(0.75))
                    .frame(width: 28, height: 28)
                    .background(
                        Circle()
                            .fill(GlassTheme.cardFill(scheme))
                            .overlay(Circle().stroke(GlassTheme.cardStroke(scheme), lineWidth: 1))
                            .shadow(color: GlassTheme.softShadow(scheme), radius: 4, y: 2)
                    )
            }
            .buttonStyle(.plain)
            .disabled(store.isRefreshing)
            .help("手动拉取 Antigravity 与 Codex 最新额度（不消耗 Token）")
        }
    }

    private var shortSyncLabel: String {
        guard let updatedAt = currentCard?.updatedAt else { return "待同步" }
        let diff = max(0, store.now.timeIntervalSince(updatedAt))
        if diff < 60 { return "刚刚" }
        if diff < 3600 { return "\(Int(diff / 60))分前" }
        if diff < 86400 { return "\(Int(diff / 3600))时前" }
        return "\(Int(diff / 86400))天前"
    }
}

// MARK: - Glass Navigation Capsule (Antigravity | Codex | 设置)

private struct GlassNavTabs: View {
    @ObservedObject var store: QuotaStore
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        HStack(spacing: 4) {
            ForEach(QuotaProvider.allCases) { provider in
                let selected = !store.showSettings && store.popoverProvider == provider
                Button {
                    withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                        store.showSettings = false
                        store.popoverProvider = provider
                    }
                } label: {
                    HStack(spacing: 6) {
                        ProviderLogo(provider: provider, size: 13)
                            .opacity(selected ? 1.0 : 0.6)
                        Text(provider.label)
                            .font(.system(size: 12.5, weight: selected ? .semibold : .medium))
                            .foregroundStyle(selected ? .primary : .secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 7)
                    .background(
                        Capsule()
                            .fill(selected ? GlassTheme.cardFill(scheme) : Color.clear)
                            .overlay(
                                Capsule()
                                    .stroke(selected ? GlassTheme.cardStroke(scheme) : Color.clear, lineWidth: 1)
                            )
                            .shadow(color: selected ? GlassTheme.softShadow(scheme) : .clear, radius: 5, y: 2)
                    )
                }
                .buttonStyle(.plain)
            }

            let settingsSelected = store.showSettings
            Button {
                withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                    store.showSettings.toggle()
                }
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "slider.horizontal.3")
                        .font(.system(size: 12, weight: .medium))
                    Text("设置")
                        .font(.system(size: 12.5, weight: settingsSelected ? .semibold : .medium))
                }
                .foregroundStyle(settingsSelected ? .primary : .secondary)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 7)
                .background(
                    Capsule()
                        .fill(settingsSelected ? GlassTheme.cardFill(scheme) : Color.clear)
                        .overlay(
                            Capsule()
                                .stroke(settingsSelected ? GlassTheme.cardStroke(scheme) : Color.clear, lineWidth: 1)
                        )
                        .shadow(color: settingsSelected ? GlassTheme.softShadow(scheme) : .clear, radius: 5, y: 2)
                )
            }
            .buttonStyle(.plain)
        }
        .padding(4)
        .background(
            Capsule()
                .fill(GlassTheme.pillWell(scheme))
                .overlay(Capsule().stroke(GlassTheme.pillWellStroke(scheme), lineWidth: 1))
        )
    }
}

// MARK: - Group Detail Card (Replicating CPU / Memory Card)

private struct GlassGroupDetailCard: View {
    let group: QuotaGroupItem
    let provider: QuotaProvider
    let now: Date
    let showRemaining: Bool
    @Environment(\.colorScheme) private var scheme

    private var primaryWindow: QuotaWindowItem? {
        group.windows.first(where: { $0.kind == .weekly }) ?? group.windows.first
    }

    private var themeColors: (accent: Color, iconBg: [Color], symbol: String) {
        if provider == .codex {
            return (
                GlassTheme.ringTeal,
                [Color(red: 0.12, green: 0.75, blue: 0.62), Color(red: 0.05, green: 0.54, blue: 0.46)],
                "terminal.fill"
            )
        }
        if group.title.contains("Gemini") {
            return (
                GlassTheme.ringBlue,
                [Color(red: 0.12, green: 0.56, blue: 1.0), Color(red: 0.06, green: 0.40, blue: 0.92)],
                "sparkles"
            )
        }
        return (
            GlassTheme.ringMagenta,
            [Color(red: 0.88, green: 0.24, blue: 0.62), Color(red: 0.62, green: 0.24, blue: 0.86)],
            "cpu"
        )
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Header
            HStack {
                HStack(spacing: 9) {
                    GradientIconTile(symbol: themeColors.symbol, colors: themeColors.iconBg)
                    Text(group.title)
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(.primary)
                }

                Spacer()

                Text("\(group.windows.count) 个周期")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.secondary)
            }

            // Main row: Ring Gauge on left + Summary & Metric Pills on right
            if let primary = primaryWindow {
                let pct = primary.displayPercent(showRemaining: showRemaining)
                let frac = primary.displayFraction(showRemaining: showRemaining)
                let ringColor = gaugeColor(for: primary, base: themeColors.accent)

                HStack(alignment: .center, spacing: 14) {
                    // Single Ring Gauge (like CPU 3% ring)
                    ZStack {
                        Circle()
                            .stroke(Color.primary.opacity(0.09), lineWidth: 8.5)
                        if frac > 0.001 {
                            Circle()
                                .trim(from: 0, to: max(0.03, frac))
                                .stroke(ringColor, style: StrokeStyle(lineWidth: 8.5, lineCap: .round))
                                .rotationEffect(.degrees(-90))
                        }
                        VStack(spacing: 1) {
                            HStack(alignment: .firstTextBaseline, spacing: 1) {
                                Text("\(pct)")
                                    .font(.system(size: 20, weight: .bold).monospacedDigit())
                                    .foregroundStyle(.primary)
                                Text("%")
                                    .font(.system(size: 10.5, weight: .semibold))
                                    .foregroundStyle(.secondary)
                            }
                            Text(primary.kind == .weekly ? "7 天" : "5 小时")
                                .font(.system(size: 9.5, weight: .medium))
                                .foregroundStyle(.secondary)
                        }
                    }
                    .frame(width: 76, height: 76)

                    // Right side: status line + Metric Pills + segmented dot bar
                    VStack(alignment: .leading, spacing: 8) {
                        Text(summaryLine(for: primary))
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)

                        // Mini Metric Pills (like LOAD / TEMP / UPTIME)
                        HStack(spacing: 7) {
                            ForEach(group.windows) { win in
                                VStack(alignment: .leading, spacing: 2.5) {
                                    Text(win.kind == .weekly ? "7 天周期" : (win.kind == .fiveHour ? "5 小时" : win.shortLabel))
                                        .font(.system(size: 9.5, weight: .semibold))
                                        .foregroundStyle(.secondary)
                                    Text("\(win.displayPercent(showRemaining: showRemaining))%")
                                        .font(.system(size: 13.5, weight: .bold).monospacedDigit())
                                        .foregroundStyle(.primary)
                                    Text(shortResetText(for: win))
                                        .font(.system(size: 9.5))
                                        .foregroundStyle(.secondary)
                                        .lineLimit(1)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.horizontal, 9)
                                .padding(.vertical, 7)
                                .background(
                                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                                        .fill(GlassTheme.metricTileFill(scheme))
                                )
                            }
                        }

                        // Segmented micro-pill bar (echoing the bottom blue capsule dots in screenshot)
                        SegmentedMicroBar(fraction: frac, activeColor: ringColor)
                    }
                }
            }
        }
        .padding(15)
        .glassCardStyle(scheme)
    }

    private func gaugeColor(for window: QuotaWindowItem, base: Color) -> Color {
        if showRemaining {
            if window.remainingFraction <= 0.15 { return GlassTheme.dangerRed }
            if window.remainingFraction <= 0.35 { return GlassTheme.ringAmber }
            return base
        } else {
            if window.usedFraction >= 0.85 { return GlassTheme.dangerRed }
            if window.usedFraction >= 0.65 { return GlassTheme.ringAmber }
            return base
        }
    }

    private func summaryLine(for window: QuotaWindowItem) -> String {
        let usedPct = Int((window.usedFraction * 100).rounded())
        let remPct = Int((window.remainingFraction * 100).rounded())
        if window.isIdleCycle {
            return "已用 0% · 剩余 100% · 满额可用"
        }
        return "已用 \(usedPct)% · 剩余 \(remPct)%"
    }

    private func shortResetText(for window: QuotaWindowItem) -> String {
        if window.isIdleCycle { return "满额可用" }
        guard let resetDate = window.resetDate else { return "未知" }
        let rem = resetDate.timeIntervalSince(now)
        if rem <= 0 { return "即将重置" }
        let mins = max(1, Int(rem / 60))
        let days = mins / (60 * 24)
        let hours = (mins % (60 * 24)) / 60
        let m = mins % 60
        if days > 0 { return "\(days)天\(hours)时重置" }
        if hours > 0 { return "\(hours)时\(m)分重置" }
        return "\(m)分钟重置"
    }
}

private struct SegmentedMicroBar: View {
    let fraction: Double
    let activeColor: Color
    private let segments = 12

    var body: some View {
        let filledCount = Int((max(0, min(1, fraction)) * Double(segments)).rounded(.up))
        HStack(spacing: 4) {
            ForEach(0..<segments, id: \.self) { idx in
                let isLit = fraction > 0.001 && idx < filledCount
                Capsule()
                    .fill(isLit ? activeColor : Color.primary.opacity(0.11))
                    .frame(height: 4)
            }
        }
    }
}

// MARK: - Gradient Icon Tile

private struct GradientIconTile: View {
    let symbol: String
    let colors: [Color]

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing))
                .shadow(color: (colors.first ?? .blue).opacity(0.35), radius: 4, y: 2)
            Image(systemName: symbol)
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(.white)
        }
        .frame(width: 24, height: 24)
    }
}

// MARK: - Floating Bottom Glass Dock (Settings | Refresh | Quit)

private struct GlassBottomDock: View {
    @ObservedObject var store: QuotaStore
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        HStack {
            Button {
                withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                    store.showSettings.toggle()
                }
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "gearshape")
                        .font(.system(size: 12.5, weight: .medium))
                    Text(store.showSettings ? "返回" : "设置")
                        .font(.system(size: 12.5, weight: .semibold))
                }
                .foregroundStyle(store.showSettings ? GlassTheme.ringBlue : .primary)
            }
            .buttonStyle(.plain)

            Spacer()

            Button {
                store.manualRefresh()
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "arrow.triangle.2.circlepath")
                        .font(.system(size: 12, weight: .medium))
                    Text(store.isRefreshing ? "同步中..." : "立即同步")
                        .font(.system(size: 12.5, weight: .semibold))
                }
                .foregroundStyle(.primary.opacity(0.85))
            }
            .buttonStyle(.plain)
            .disabled(store.isRefreshing)

            Spacer()

            Button {
                NSApplication.shared.terminate(nil)
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "power")
                        .font(.system(size: 12, weight: .medium))
                    Text("退出")
                        .font(.system(size: 12.5, weight: .semibold))
                }
                .foregroundStyle(.primary.opacity(0.85))
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 10)
        .background(
            Capsule()
                .fill(GlassTheme.cardFill(scheme))
                .overlay(Capsule().stroke(GlassTheme.cardStroke(scheme), lineWidth: 1))
                .shadow(color: GlassTheme.softShadow(scheme), radius: 10, y: 3)
        )
    }
}

// MARK: - Settings Card (Glass Styled)

private struct GlassSettingsCard: View {
    @ObservedObject var store: QuotaStore
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                HStack(spacing: 8) {
                    GradientIconTile(symbol: "slider.horizontal.3", colors: [GlassTheme.ringBlue, GlassTheme.ringPurple])
                    Text("偏好设置")
                        .font(.system(size: 14, weight: .bold))
                }
                Spacer()
                Button("完成") {
                    withAnimation(.easeInOut(duration: 0.15)) {
                        store.showSettings = false
                    }
                }
                .buttonStyle(.plain)
                .font(.system(size: 12.5, weight: .semibold))
                .foregroundStyle(GlassTheme.ringBlue)
            }

            Divider().opacity(0.5)

            settingRow("菜单栏来源") {
                ForEach(QuotaProvider.allCases) { provider in
                    segChip(provider.label, selected: store.menuBarProvider == provider) {
                        store.menuBarProvider = provider
                    }
                }
            }

            if store.menuBarProvider == .antigravity {
                settingRow("菜单栏模型") {
                    ForEach(MenuBarModelFilter.allCases) { filter in
                        segChip(filter.label, selected: store.menuBarModelFilter == filter) {
                            store.menuBarModelFilter = filter
                        }
                    }
                }
            }

            settingRow("菜单栏样式") {
                ForEach(MenuBarIconStyle.allCases) { style in
                    segChip(style.label, selected: store.menuBarIconStyle == style) {
                        store.menuBarIconStyle = style
                    }
                }
            }

            settingRow("菜单栏周期") {
                ForEach(MenuBarWindowMode.allCases) { mode in
                    segChip(mode.label, selected: store.menuBarWindowMode == mode) {
                        store.menuBarWindowMode = mode
                    }
                }
            }

            settingRow("后台自动同步") {
                ForEach(AutoSyncInterval.allCases) { interval in
                    segChip(interval.label, selected: store.autoSyncInterval == interval) {
                        store.autoSyncInterval = interval
                    }
                }
            }

            Divider().opacity(0.5)

            Toggle("邮箱脱敏显示", isOn: $store.maskEmails)
                .font(.system(size: 12.5))
            Toggle("显示剩余百分比（默认显示已用）", isOn: $store.showRemaining)
                .font(.system(size: 12.5))
            Toggle("无缓存数据时显示预览效果", isOn: $store.useDemoWhenEmpty)
                .font(.system(size: 12.5))
            Toggle("开机自动启动", isOn: Binding(
                get: { store.launchAtLogin },
                set: { store.setLaunchAtLogin($0) }
            ))
            .font(.system(size: 12.5))
        }
        .padding(16)
        .glassCardStyle(scheme)
    }

    private func settingRow<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        HStack {
            Text(title)
                .font(.system(size: 12.5, weight: .medium))
            Spacer()
            HStack(spacing: 2) {
                content()
            }
            .padding(2.5)
            .background(Capsule().fill(GlassTheme.pillWell(scheme)))
        }
    }

    private func segChip(_ title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button {
            withAnimation(.easeInOut(duration: 0.15)) { action() }
        } label: {
            Text(title)
                .font(.system(size: 11, weight: selected ? .semibold : .medium))
                .foregroundStyle(selected ? .primary : .secondary)
                .padding(.horizontal, 8)
                .padding(.vertical, 3.5)
                .background(
                    Capsule()
                        .fill(selected ? GlassTheme.cardFill(scheme) : Color.clear)
                        .shadow(color: selected ? GlassTheme.softShadow(scheme) : .clear, radius: 2, y: 1)
                )
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Banners & Empty States

private struct GlassNoticeBanner: View {
    let icon: String
    let tint: Color
    let text: String

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: icon)
                .font(.system(size: 11))
                .foregroundStyle(tint)
            Text(text)
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
            Spacer()
        }
        .padding(.horizontal, 11)
        .padding(.vertical, 7)
        .background(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .fill(tint.opacity(0.11))
        )
    }
}

private struct EmptyStateCardView: View {
    @ObservedObject var store: QuotaStore
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        VStack(spacing: 10) {
            AntigravityLogo(size: 28)
            Text("等待同步 agy 额度数据")
                .font(.system(size: 14, weight: .semibold))
            Text("请在终端启动一次 `agy` 会话，或点击上方刷新按钮拉取最新额度。")
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 8)
            Button("显示预览数据") {
                store.useDemoWhenEmpty = true
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 24)
        .padding(.horizontal, 16)
        .glassCardStyle(scheme)
    }
}

private struct CodexEmptyStateView: View {
    @ObservedObject var store: QuotaStore
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        VStack(spacing: 10) {
            CodexLogo(size: 28)
            Text("暂无 Codex 额度数据")
                .font(.system(size: 14, weight: .semibold))
            Text("需要本机已安装并登录 Codex CLI（`codex login`）。点击下方按钮通过官方接口同步，不消耗 Token。")
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 8)
            Button(store.isRefreshing ? "同步中..." : "立即同步") {
                store.manualRefresh(includeAgy: false)
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
            .disabled(store.isRefreshing)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 24)
        .padding(.horizontal, 16)
        .glassCardStyle(scheme)
    }
}

// MARK: - View Modifiers & Provider Logos

private extension View {
    func glassCardStyle(_ scheme: ColorScheme) -> some View {
        self
            .background(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(GlassTheme.cardFill(scheme))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .stroke(GlassTheme.cardStroke(scheme), lineWidth: 1)
            )
            .shadow(color: GlassTheme.softShadow(scheme), radius: 12, y: 4)
    }
}

struct AntigravityLogoShape: Shape {
    func path(in rect: CGRect) -> Path {
        let w = rect.width
        let h = rect.height
        var path = Path()
        path.move(to: CGPoint(x: w * 0.14, y: h * 0.90))
        path.addCurve(
            to: CGPoint(x: w * 0.50, y: h * 0.10),
            control1: CGPoint(x: w * 0.26, y: h * 0.56),
            control2: CGPoint(x: w * 0.38, y: h * 0.10)
        )
        path.addCurve(
            to: CGPoint(x: w * 0.86, y: h * 0.90),
            control1: CGPoint(x: w * 0.62, y: h * 0.10),
            control2: CGPoint(x: w * 0.74, y: h * 0.56)
        )
        path.addCurve(
            to: CGPoint(x: w * 0.50, y: h * 0.62),
            control1: CGPoint(x: w * 0.76, y: h * 0.78),
            control2: CGPoint(x: w * 0.64, y: h * 0.62)
        )
        path.addCurve(
            to: CGPoint(x: w * 0.14, y: h * 0.90),
            control1: CGPoint(x: w * 0.36, y: h * 0.62),
            control2: CGPoint(x: w * 0.24, y: h * 0.78)
        )
        path.closeSubpath()
        return path
    }
}

struct AntigravityLogo: View {
    var size: CGFloat = 18

    var body: some View {
        AntigravityLogoShape()
            .fill(
                LinearGradient(
                    colors: [
                        Color(red: 0.30, green: 0.55, blue: 0.98),
                        Color(red: 0.16, green: 0.33, blue: 0.85)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
            .frame(width: size, height: size)
    }
}

struct CodexLogoShape: Shape {
    func path(in rect: CGRect) -> Path {
        let w = rect.width
        let h = rect.height
        var path = Path()
        path.move(to: CGPoint(x: rect.minX + w * 0.22, y: rect.minY + h * 0.28))
        path.addLine(to: CGPoint(x: rect.minX + w * 0.48, y: rect.minY + h * 0.50))
        path.addLine(to: CGPoint(x: rect.minX + w * 0.22, y: rect.minY + h * 0.72))
        path.move(to: CGPoint(x: rect.minX + w * 0.54, y: rect.minY + h * 0.74))
        path.addLine(to: CGPoint(x: rect.minX + w * 0.80, y: rect.minY + h * 0.74))
        return path
    }
}

struct CodexLogo: View {
    var size: CGFloat = 18

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.26, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [Color(red: 0.16, green: 0.17, blue: 0.20), Color(red: 0.06, green: 0.55, blue: 0.47)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
            CodexLogoShape()
                .stroke(Color.white, style: StrokeStyle(lineWidth: max(1.2, size * 0.11), lineCap: .round, lineJoin: .round))
        }
        .frame(width: size, height: size)
    }
}

struct ProviderLogo: View {
    let provider: QuotaProvider
    var size: CGFloat = 14

    var body: some View {
        switch provider {
        case .antigravity: AntigravityLogo(size: size)
        case .codex: CodexLogo(size: size)
        }
    }
}
