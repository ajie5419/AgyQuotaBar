import SwiftUI

@main
struct AgyQuotaBarApp: App {
    @StateObject private var store = QuotaStore()

    var body: some Scene {
        MenuBarExtra {
            QuotaPopoverView(store: store)
        } label: {
            Image(nsImage: MenuBarIconRenderer.render(
                style: store.menuBarIconStyle,
                mode: store.menuBarWindowMode,
                fiveHourFraction: store.windowDisplayFraction(for: .fiveHour),
                weeklyFraction: store.windowDisplayFraction(for: .weekly),
                fiveHourPercent: store.activeCard?.percent(for: .fiveHour, showRemaining: store.showRemaining),
                weeklyPercent: store.activeCard?.percent(for: .weekly, showRemaining: store.showRemaining)
            ))
            .accessibilityLabel("Antigravity 额度 \(store.menuBarText)")
        }
        .menuBarExtraStyle(.window)
    }
}
