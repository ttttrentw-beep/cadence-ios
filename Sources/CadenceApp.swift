import SwiftUI

@main
struct CadenceApp: App {
    @StateObject private var store = CadenceStore()
    @State private var selectedTab = 0

    var body: some Scene {
        WindowGroup {
            Group {
                if !store.state.onboarding.completed {
                    OnboardingQuizView()
                        .environmentObject(store)
                } else {
                    TabView(selection: $selectedTab) {
                        TodayView(onJumpToShield: { selectedTab = 1 })
                            .tabItem {
                                Label("Today", systemImage: "checkmark.circle.fill")
                            }
                            .tag(0)

                        ShieldView()
                            .tabItem {
                                Label("Shield", systemImage: "shield.lefthalf.filled")
                            }
                            .tag(1)

                        FriendsView()
                            .tabItem {
                                Label("Friends", systemImage: "person.2.fill")
                            }
                            .tag(2)

                        StatsView()
                            .tabItem {
                                Label("Stats", systemImage: "chart.bar.fill")
                            }
                            .tag(3)
                    }
                    .tint(Color.cadencePrimary)
                    .environmentObject(store)
                    .fullScreenCover(item: $store.activeBlockOverlay) { target in
                        AppBlockOverlayView(target: target) {
                            selectedTab = 0
                        }
                        .environmentObject(store)
                    }
                    .fullScreenCover(isPresented: $store.showLockOverrideGuard) {
                        FrictionGuardView(isLockOverride: !store.guardIsStrictUnlock)
                            .environmentObject(store)
                    }
                    .alert(item: $store.pendingRankUp) { tier in
                        Alert(
                            title: Text("Rank Up — \(tier.name)!"),
                            message: Text("You reached \(store.state.xp) total XP. Keep your habits locked in!"),
                            dismissButton: .default(Text("Let's go")) {
                                store.pendingRankUp = nil
                            }
                        )
                    }
                }
            }
            .preferredColorScheme(.dark)
            .onOpenURL { url in
                store.handleDeepLink(url)
            }
        }
    }
}
