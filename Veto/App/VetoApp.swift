import SwiftUI

@main
struct VetoApp: App {
    @StateObject private var model: AppModel
    @StateObject private var pro: ProEntitlement

    @MainActor
    init() {
        FontRegistry.registerBundledFonts()
        _model = StateObject(wrappedValue: AppModel())
        _pro = StateObject(wrappedValue: ProEntitlement.shared)
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(model)
                .environmentObject(pro)
                .preferredColorScheme(.dark)
                .tint(Theme.veto)
                .task {
                    await pro.start()
                    await pro.loadProducts()
                    await model.refreshTodayPack()
                }
        }
    }
}

struct RootView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        Group {
            if model.data.onboarded {
                MainTabs()
            } else {
                OnboardingFlow()
            }
        }
        .background(Theme.surface0.ignoresSafeArea())
        .animation(.easeOut(duration: 0.25), value: model.data.onboarded)
    }
}

struct MainTabs: View {
    @EnvironmentObject private var model: AppModel
    @State private var tab: AppTab = .today

    var body: some View {
        TabView(selection: $tab) {
            TodayView(openScore: { tab = .score })
                .tabItem { Label("Today", systemImage: "calendar") }
                .tag(AppTab.today)
            PracticeView()
                .tabItem { Label("Practice", systemImage: "square.stack.3d.up") }
                .tag(AppTab.practice)
            ScoreView()
                .tabItem { Label("Score", systemImage: "chart.bar") }
                .tag(AppTab.score)
            YouView()
                .tabItem { Label("You", systemImage: "person") }
                .tag(AppTab.you)
        }
        .onAppear {
            if let initial = model.launchTab { tab = initial }
        }
    }
}
