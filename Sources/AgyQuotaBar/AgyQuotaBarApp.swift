import SwiftUI

@main
struct AgyQuotaBarApp: App {
    @StateObject private var store = QuotaStore()

    var body: some Scene {
        MenuBarExtra {
            QuotaPopoverView(store: store)
        } label: {
            Image(nsImage: MenuBarIconRenderer.render(
                provider: store.menuBarProvider,
                style: store.menuBarIconStyle,
                mode: store.menuBarWindowMode,
                fiveHourFraction: store.windowDisplayFraction(for: .fiveHour),
                weeklyFraction: store.windowDisplayFraction(for: .weekly),
                fiveHourPercent: store.menuBarPercent(for: .fiveHour),
                weeklyPercent: store.menuBarPercent(for: .weekly)
            ))
            .accessibilityLabel("Antigravity 额度 \(store.menuBarText)")
        }
        .menuBarExtraStyle(.window)
    }
}
