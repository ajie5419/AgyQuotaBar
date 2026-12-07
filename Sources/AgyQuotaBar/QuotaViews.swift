import SwiftUI

// MARK: - Palette (Variant B: Bento Dashboard)

private enum Theme {
    static let panelBg = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(calibratedWhite: 0.11, alpha: 1.0)
            : NSColor(calibratedRed: 0.957, green: 0.961, blue: 0.969, alpha: 1.0)
    })

    static let surfaceBg = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(calibratedWhite: 0.165, alpha: 1.0)
            : NSColor(calibratedWhite: 1.0, alpha: 1.0)
    })

    static let surfaceBorder = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(calibratedWhite: 0.25, alpha: 1.0)
            : NSColor(calibratedRed: 0.902, green: 0.910, blue: 0.933, alpha: 1.0)
    })

    static let trackBg = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(calibratedWhite: 0.26, alpha: 1.0)
            : NSColor(calibratedRed: 0.925, green: 0.933, blue: 0.949, alpha: 1.0)
    })

    static let segBg = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(calibratedWhite: 0.20, alpha: 1.0)
            : NSColor(calibratedWhite: 0.0, alpha: 0.06)
    })

    static let accentBlue = Color(red: 0.23, green: 0.43, blue: 0.96)
    static let accentIndigo = Color(red: 0.39, green: 0.40, blue: 0.95)
    static let planChipBg = Color(red: 0.93, green: 0.95, blue: 1.0)

    static let goodGreen = Color(red: 0.09, green: 0.64, blue: 0.29)
    static let goodGreenFill = Color(red: 0.13, green: 0.77, blue: 0.37)
    static let warnAmber = Color(red: 0.88, green: 0.54, blue: 0.08)
    static let dangerRed = Color(red: 0.86, green: 0.23, blue: 0.23)
    static let idleGray = Color(red: 0.61, green: 0.64, blue: 0.69)
}

// MARK: - Antigravity Vector Mark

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

// MARK: - Main Popover View (Variant B)

struct QuotaPopoverView: View {
    @ObservedObject var store: QuotaStore

    var body: some View {
        VStack(spacing: 12) {
            BentoHeaderBar(store: store)

            if store.showSettings {
                SettingsCardView(store: store)
            } else {
                contentBody
            }

            FooterBarView(store: store)
        }
        .padding(16)
        .frame(width: 448)
        .fixedSize(horizontal: false, vertical: true)
        .background(Theme.panelBg)
    }

    @ViewBuilder
    private var contentBody: some View {
        let cards = store.displayedCards
        if cards.isEmpty {
            EmptyStateCardView(store: store)
        } else {
            VStack(spacing: 16) {
                if let err = store.refreshError {
                    HStack(spacing: 6) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .font(.system(size: 11))
                            .foregroundStyle(Theme.warnAmber)
                        Text(err)
                            .font(.system(size: 11.5))
                            .foregroundStyle(.secondary)
                        Spacer()
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(
                        RoundedRectangle(cornerRadius: 9)
                            .fill(Theme.warnAmber.opacity(0.10))
                    )
                }
                if !store.hasLiveData {
                    DemoBannerView()
                }
                ForEach(cards) { card in
                    BentoAccountSection(
                        card: card,
                        now: store.now,
                        isRefreshing: store.isRefreshing && card.isActive,
                        maskEmail: store.maskEmails,
                        showRemaining: store.showRemaining,
                        onToggleMask: { store.maskEmails.toggle() }
                    )
                }
            }
        }
    }
}

// MARK: - Top Header Bar

private struct BentoHeaderBar: View {
    @ObservedObject var store: QuotaStore

    var body: some View {
        HStack(spacing: 8) {
            HStack(spacing: 8) {
                AntigravityLogo(size: 18)
                Text("Antigravity 额度")
                    .font(.system(size: 14.5, weight: .bold))
                    .foregroundStyle(.primary)
            }

            Spacer()

            // Segmented capsule toggle: 已用 / 剩余
            HStack(spacing: 2) {
                segmentButton(title: "已用", selected: !store.showRemaining) {
                    withAnimation(.easeInOut(duration: 0.15)) {
                        store.showRemaining = false
                    }
                }
                segmentButton(title: "剩余", selected: store.showRemaining) {
                    withAnimation(.easeInOut(duration: 0.15)) {
                        store.showRemaining = true
                    }
                }
            }
            .padding(2.5)
            .background(Capsule().fill(Theme.segBg))

            Button {
                store.manualRefresh()
            } label: {
                Group {
                    if store.isRefreshing {
                        ProgressView()
                            .controlSize(.small)
                            .scaleEffect(0.72)
                    } else {
                        Image(systemName: "arrow.clockwise")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(.secondary)
                    }
                }
                .frame(width: 26, height: 26)
                .background(Circle().fill(Theme.segBg))
            }
            .buttonStyle(.plain)
            .disabled(store.isRefreshing)
            .help("手动拉取最新额度（约 3 秒，不消耗 Token）")
        }
    }

    private func segmentButton(title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 11.5, weight: selected ? .semibold : .medium))
                .foregroundStyle(selected ? .primary : .secondary)
                .padding(.horizontal, 10)
                .padding(.vertical, 3.5)
                .background(
                    Capsule()
                        .fill(selected ? Theme.surfaceBg : Color.clear)
                        .shadow(color: selected ? Color.black.opacity(0.08) : .clear, radius: 1.5, y: 0.5)
                )
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Account Section (Strip + Bento Grids)

private struct BentoAccountSection: View {
    let card: AccountCardModel
    let now: Date
    let isRefreshing: Bool
    let maskEmail: Bool
    let showRemaining: Bool
    let onToggleMask: () -> Void

    private let columns = [
        GridItem(.flexible(), spacing: 9),
        GridItem(.flexible(), spacing: 9)
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            // Account Info Strip
            HStack(spacing: 10) {
                ZStack {
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [Theme.accentBlue, Theme.accentIndigo],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 30, height: 30)
                    Text(card.avatarLetter)
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(.white)
                }

                VStack(alignment: .leading, spacing: 2) {
                    Button(action: onToggleMask) {
                        Text(card.maskedEmail(maskEmail))
                            .font(.system(size: 13.5, weight: .bold))
                            .foregroundStyle(.primary)
                            .lineLimit(1)
                    }
                    .buttonStyle(.plain)
                    .help("点击切换邮箱脱敏显示")

                    HStack(spacing: 5) {
                        Circle()
                            .fill(isRefreshing ? Theme.accentBlue : (card.isActive ? Theme.goodGreenFill : Theme.idleGray))
                            .frame(width: 6, height: 6)
                        Text(isRefreshing ? "正在拉取最新额度..." : "\(card.updatedAgoText(now: now)) · \(card.isActive ? "活跃中" : "历史缓存")")
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                    }
                }

                Spacer()

                Text(card.planTitle)
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundStyle(Theme.accentBlue)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .fill(Theme.planChipBg)
                    )
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .fill(Theme.surfaceBg)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .stroke(Theme.surfaceBorder, lineWidth: 1)
            )

            // Model Groups -> 2-column Bento Tiles
            if card.groups.isEmpty {
                Text("暂未上报额度数据")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .padding(.vertical, 6)
            } else {
                ForEach(card.groups) { group in
                    VStack(alignment: .leading, spacing: 7) {
                        Text(group.title)
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundStyle(.secondary)
                            .padding(.leading, 2)

                        LazyVGrid(columns: columns, spacing: 9) {
                            ForEach(group.windows) { window in
                                BentoQuotaTile(
                                    window: window,
                                    now: now,
                                    showRemaining: showRemaining
                                )
                            }
                        }
                    }
                }
            }
        }
    }
}

// MARK: - Single Bento Tile

private struct BentoQuotaTile: View {
    let window: QuotaWindowItem
    let now: Date
    let showRemaining: Bool

    private var fraction: Double {
        window.displayFraction(showRemaining: showRemaining)
    }

    private var percent: Int {
        window.displayPercent(showRemaining: showRemaining)
    }

    private var isZeroUsed: Bool {
        !showRemaining && window.usedFraction <= 0.0001
    }

    private var accentColor: Color {
        if isZeroUsed {
            return Theme.idleGray
        }
        if showRemaining {
            if window.remainingFraction > 0.50 { return Theme.goodGreen }
            if window.remainingFraction > 0.20 { return Theme.warnAmber }
            return Theme.dangerRed
        } else {
            if window.usedFraction < 0.60 { return Theme.goodGreen }
            if window.usedFraction < 0.85 { return Theme.warnAmber }
            return Theme.dangerRed
        }
    }

    private var barFillColor: Color {
        if isZeroUsed {
            return Theme.idleGray
        }
        if showRemaining {
            if window.remainingFraction > 0.50 { return Theme.goodGreenFill }
            if window.remainingFraction > 0.20 { return Theme.warnAmber }
            return Theme.dangerRed
        } else {
            if window.usedFraction < 0.60 { return Theme.goodGreenFill }
            if window.usedFraction < 0.85 { return Theme.warnAmber }
            return Theme.dangerRed
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text(window.shortLabel)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                Text("\(percent)%")
                    .font(.system(size: 21, weight: .bold).monospacedDigit())
                    .foregroundStyle(accentColor)
            }

            // Progress bar with optional subtle elapsed-time marker
            GeometryReader { geo in
                let trackW = max(1, geo.size.width)
                let fillW: CGFloat = {
                    if fraction <= 0.0001 { return 0 }
                    return max(7, trackW * CGFloat(fraction))
                }()
                let markerX: CGFloat? = {
                    guard !showRemaining, let elapsed = window.elapsedTimeFraction(now: now) else {
                        return nil
                    }
                    return max(3, min(trackW - 3, trackW * CGFloat(elapsed)))
                }()

                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Theme.trackBg)
                        .frame(height: 6.5)

                    if fillW > 0 {
                        Capsule()
                            .fill(barFillColor)
                            .frame(width: fillW, height: 6.5)
                    }

                    if let markerX {
                        RoundedRectangle(cornerRadius: 1)
                            .fill(Color.primary.opacity(0.32))
                            .frame(width: 2, height: 10)
                            .position(x: markerX, y: 5)
                    }
                }
            }
            .frame(height: 10)

            Text(window.resetSubtitle(now: now))
                .font(.system(size: 10.5))
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .truncationMode(.tail)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 11)
        .background(
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .fill(Theme.surfaceBg)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .stroke(Theme.surfaceBorder, lineWidth: 1)
        )
    }
}

// MARK: - Demo Banner & Empty State

private struct DemoBannerView: View {
    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "info.circle.fill")
                .font(.system(size: 11.5))
                .foregroundStyle(Theme.accentBlue)
            Text("预览模式 · 在终端运行一次 `agy` 即可同步真实额度")
                .font(.system(size: 11.5))
                .foregroundStyle(.secondary)
            Spacer()
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(
            RoundedRectangle(cornerRadius: 9)
                .fill(Theme.accentBlue.opacity(0.08))
        )
    }
}

private struct EmptyStateCardView: View {
    @ObservedObject var store: QuotaStore

    var body: some View {
        VStack(spacing: 10) {
            AntigravityLogo(size: 28)
            Text("等待同步 agy 额度数据")
                .font(.system(size: 14, weight: .semibold))
            Text("请在终端启动一次 `agy` 会话，statusLine 钩子会自动把额度同步到这里。")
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
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Theme.surfaceBg)
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(Theme.surfaceBorder, lineWidth: 1)
                )
        )
    }
}

// MARK: - Settings Card

private struct SettingsCardView: View {
    @ObservedObject var store: QuotaStore

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("设置")
                    .font(.system(size: 14.5, weight: .bold))
                Spacer()
                Button("完成") {
                    store.showSettings = false
                }
                .buttonStyle(.plain)
                .font(.system(size: 12.5, weight: .semibold))
                .foregroundStyle(Theme.accentBlue)
            }

            Divider()

            HStack {
                Text("菜单栏样式")
                    .font(.system(size: 13))
                Spacer()
                HStack(spacing: 2) {
                    ForEach(MenuBarIconStyle.allCases) { style in
                        let selected = store.menuBarIconStyle == style
                        Button {
                            withAnimation(.easeInOut(duration: 0.15)) {
                                store.menuBarIconStyle = style
                            }
                        } label: {
                            Text(style.label)
                                .font(.system(size: 11.5, weight: selected ? .semibold : .medium))
                                .foregroundStyle(selected ? .primary : .secondary)
                                .padding(.horizontal, 9)
                                .padding(.vertical, 3.5)
                                .background(
                                    Capsule()
                                        .fill(selected ? Theme.surfaceBg : Color.clear)
                                        .shadow(color: selected ? Color.black.opacity(0.08) : .clear, radius: 1.5, y: 0.5)
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(2.5)
                .background(Capsule().fill(Theme.segBg))
            }

            HStack {
                Text("菜单栏显示周期")
                    .font(.system(size: 13))
                Spacer()
                HStack(spacing: 2) {
                    ForEach(MenuBarWindowMode.allCases) { mode in
                        let selected = store.menuBarWindowMode == mode
                        Button {
                            withAnimation(.easeInOut(duration: 0.15)) {
                                store.menuBarWindowMode = mode
                            }
                        } label: {
                            Text(mode.label)
                                .font(.system(size: 11.5, weight: selected ? .semibold : .medium))
                                .foregroundStyle(selected ? .primary : .secondary)
                                .padding(.horizontal, 9)
                                .padding(.vertical, 3.5)
                                .background(
                                    Capsule()
                                        .fill(selected ? Theme.surfaceBg : Color.clear)
                                        .shadow(color: selected ? Color.black.opacity(0.08) : .clear, radius: 1.5, y: 0.5)
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(2.5)
                .background(Capsule().fill(Theme.segBg))
            }

            HStack {
                Text("后台自动同步")
                    .font(.system(size: 13))
                Spacer()
                HStack(spacing: 2) {
                    ForEach(AutoSyncInterval.allCases) { interval in
                        let selected = store.autoSyncInterval == interval
                        Button {
                            withAnimation(.easeInOut(duration: 0.15)) {
                                store.autoSyncInterval = interval
                            }
                        } label: {
                            Text(interval.label)
                                .font(.system(size: 11.5, weight: selected ? .semibold : .medium))
                                .foregroundStyle(selected ? .primary : .secondary)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3.5)
                                .background(
                                    Capsule()
                                        .fill(selected ? Theme.surfaceBg : Color.clear)
                                        .shadow(color: selected ? Color.black.opacity(0.08) : .clear, radius: 1.5, y: 0.5)
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(2.5)
                .background(Capsule().fill(Theme.segBg))
            }

            Toggle("邮箱脱敏显示", isOn: $store.maskEmails)
                .font(.system(size: 13))

            Toggle("显示剩余百分比（默认显示已用）", isOn: $store.showRemaining)
                .font(.system(size: 13))

            Toggle("无缓存数据时显示预览效果", isOn: $store.useDemoWhenEmpty)
                .font(.system(size: 13))

            Toggle("开机自动启动", isOn: Binding(
                get: { store.launchAtLogin },
                set: { store.setLaunchAtLogin($0) }
            ))
            .font(.system(size: 13))

            Divider()

            HStack {
                Text("缓存文件: ~/.cache/agy-quota/accounts.json")
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
                Spacer()
            }

            HStack {
                Spacer()
                Button(role: .destructive) {
                    NSApplication.shared.terminate(nil)
                } label: {
                    Text("退出 AgyQuota")
                        .font(.system(size: 12, weight: .medium))
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Theme.surfaceBg)
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(Theme.surfaceBorder, lineWidth: 1)
                )
        )
    }
}

// MARK: - Footer Bar

private struct FooterBarView: View {
    @ObservedObject var store: QuotaStore

    var body: some View {
        HStack(spacing: 8) {
            HStack(spacing: 7) {
                ZStack(alignment: .trailing) {
                    Capsule()
                        .fill(Color.secondary.opacity(0.32))
                        .frame(width: 26, height: 15)
                    Circle()
                        .fill(Color.white)
                        .frame(width: 11, height: 11)
                        .padding(.trailing, 2)
                        .shadow(color: .black.opacity(0.15), radius: 1, y: 0.5)
                    Image(systemName: "sparkle")
                        .font(.system(size: 7, weight: .bold))
                        .foregroundStyle(Color.white.opacity(0.9))
                        .padding(.trailing, 15)
                }

                Text("AgyQuota")
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Button {
                store.maskEmails.toggle()
            } label: {
                Image(systemName: store.maskEmails ? "eye.slash" : "eye")
                    .font(.system(size: 13.5))
                    .foregroundStyle(.secondary)
                    .frame(width: 26, height: 26)
            }
            .buttonStyle(.plain)
            .help(store.maskEmails ? "显示完整邮箱" : "隐藏邮箱")

            Button {
                withAnimation(.easeInOut(duration: 0.15)) {
                    store.showSettings.toggle()
                }
            } label: {
                Image(systemName: "gearshape")
                    .font(.system(size: 14))
                    .foregroundStyle(store.showSettings ? Theme.accentBlue : .secondary)
                    .frame(width: 26, height: 26)
            }
            .buttonStyle(.plain)
            .help("设置")
        }
        .padding(.horizontal, 2)
        .padding(.top, 2)
    }
}
