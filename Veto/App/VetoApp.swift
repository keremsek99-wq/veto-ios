import SwiftUI
import UIKit

@main
struct VetoApp: App {
    @StateObject private var model: AppModel
    @StateObject private var pro: ProEntitlement

    @MainActor
    init() {
        FontRegistry.registerBundledFonts()
        VetoApp.styleNavigationBars()
        _model = StateObject(wrappedValue: AppModel())
        _pro = StateObject(wrappedValue: ProEntitlement.shared)
    }

    /// Large titles in Unbounded so the You tab matches the other tabs' headers.
    private static func styleNavigationBars() {
        let ink = UIColor(Theme.ink)
        let large = UIFont(name: "Unbounded-Bold", size: 28) ?? .systemFont(ofSize: 28, weight: .bold)
        let inline = UIFont(name: "Unbounded-SemiBold", size: 17) ?? .systemFont(ofSize: 17, weight: .semibold)
        let appearance = UINavigationBarAppearance()
        appearance.configureWithTransparentBackground()
        appearance.largeTitleTextAttributes = [.font: large, .foregroundColor: ink]
        appearance.titleTextAttributes = [.font: inline, .foregroundColor: ink]
        UINavigationBar.appearance().standardAppearance = appearance
        UINavigationBar.appearance().scrollEdgeAppearance = appearance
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
