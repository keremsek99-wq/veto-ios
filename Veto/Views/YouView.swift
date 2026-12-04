import StoreKit
import SwiftUI

struct YouView: View {
    @EnvironmentObject private var model: AppModel
    @EnvironmentObject private var pro: ProEntitlement
    @State private var showPaywall = false
    @State private var showManage = false
    @State private var confirmReset = false
    @State private var showHow = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("You")
                .font(Theme.display(28, .bold, relativeTo: .largeTitle))
                .foregroundStyle(Theme.ink)
                .frame(minHeight: 44)
                .padding(.horizontal, 20)
                .padding(.top, 8)
            List {
                Section {
                    ForEach(Track.allCases) { track in
                        Toggle(isOn: binding(for: track)) {
                            Label {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(track.title).font(Theme.text(16, weight: .semibold))
                                    Text(track.subtitle).font(Theme.text(13)).foregroundStyle(Theme.inkMuted)
                                }
                            } icon: {
                                Image(systemName: track.symbol).foregroundStyle(Theme.trust)
                            }
                        }
                        .tint(Theme.veto)
                    }
                } header: {
                    sectionTitle("Your tracks")
                } footer: {
                    Text("Practice draws from these. Keep at least one.")
                        .foregroundStyle(Theme.inkFaint)
                }
                .listRowBackground(Theme.surface100)

                Section {
                    HStack {
                        Text("Plan")
                        Spacer()
                        Text(pro.isPro ? "VETO Pro" : "Free")
                            .font(Theme.mono(14, bold: true))
                            .foregroundStyle(pro.isPro ? Theme.veto : Theme.inkMuted)
                    }
                    if pro.isPro {
                        Button("Manage subscription") { showManage = true }
                    } else {
                        Button("Get VETO Pro") { showPaywall = true }
                            .foregroundStyle(Theme.veto)
                    }
                    Button("Restore purchase") { Task { await pro.restore() } }
                    if let message = pro.message {
                        Text(message)
                            .font(Theme.text(14))
                            .foregroundStyle(Theme.inkMuted)
                    }
                } header: {
                    sectionTitle("Subscription")
                }
                .listRowBackground(Theme.surface100)

                Section {
                    row("Veto Score", "\(model.data.score)")
                    row("Tier", model.tier.title)
                    row("Streak", "\(model.streak) days")
                    row("Cards reviewed", "\(model.data.answers.count)")
                } header: {
                    sectionTitle("Record")
                }
                .listRowBackground(Theme.surface100)

                Section {
                    Button("How VETO works") { showHow = true }
                    Link("Privacy policy", destination: AppConfig.privacyURL)
                    Link("Terms of use", destination: AppConfig.termsURL)
                    row("Version", appVersion)
                } header: {
                    sectionTitle("About")
                } footer: {
                    Text("Your answers stay on this phone. There are no accounts.")
                        .foregroundStyle(Theme.inkFaint)
                }
                .listRowBackground(Theme.surface100)

                Section {
                    Button("Reset progress", role: .destructive) { confirmReset = true }
                } footer: {
                    Text("Sets your score back to 600 and clears your history. Your subscription is not affected.")
                        .foregroundStyle(Theme.inkFaint)
                }
                .listRowBackground(Theme.surface100)
            }
            .scrollContentBackground(.hidden)
            .foregroundStyle(Theme.ink)
            .tint(Theme.trust)
        }
        .background(Theme.surface0.ignoresSafeArea())
        .sheet(isPresented: $showPaywall) {
            PaywallView(onDone: { showPaywall = false })
                .environmentObject(model)
                .environmentObject(pro)
        }
        .sheet(isPresented: $showHow) {
            HowItWorksScreen(onBack: { showHow = false }, onNext: { showHow = false })
                .background(Theme.surface0.ignoresSafeArea())
        }
        .manageSubscriptionsSheet(isPresented: $showManage)
        .confirmationDialog("Reset all progress?", isPresented: $confirmReset, titleVisibility: .visible) {
            Button("Reset progress", role: .destructive) { model.resetProgress() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This can't be undone.")
        }
    }

    private func binding(for track: Track) -> Binding<Bool> {
        Binding(
            get: { model.data.tracks.contains(track) },
            set: { isOn in
                var tracks = model.data.tracks
                if isOn {
                    if !tracks.contains(track) { tracks.append(track) }
                } else {
                    guard tracks.count > 1 else { return }
                    tracks.removeAll { $0 == track }
                }
                model.setTracks(Track.allCases.filter { tracks.contains($0) })
            }
        )
    }

    private func row(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title)
            Spacer()
            Text(value)
                .font(Theme.mono(14))
                .foregroundStyle(Theme.inkMuted)
        }
    }

    private func sectionTitle(_ text: String) -> some View {
        Text(text.uppercased())
            .font(Theme.mono(12, bold: true))
            .tracking(2)
            .foregroundStyle(Theme.inkFaint)
    }

    private var appVersion: String {
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"
        let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "1"
        return "\(version) (\(build))"
    }
}
