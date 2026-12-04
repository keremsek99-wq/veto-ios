import StoreKit
import SwiftUI

struct PaywallView: View {
    let onDone: () -> Void

    @EnvironmentObject private var pro: ProEntitlement
    @State private var selectedID = ProEntitlement.yearlyID

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Wordmark(size: 20)
                Spacer()
                Button(action: onDone) {
                    Image(systemName: "xmark")
                        .font(.system(size: 18, weight: .semibold))
                        .frame(width: 44, height: 44, alignment: .trailing)
                }
                .foregroundStyle(Theme.inkMuted)
                .accessibilityLabel("Close")
            }
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    Text("Get harder to fool.")
                        .font(Theme.display(32, .bold, relativeTo: .largeTitle))
                        .foregroundStyle(Theme.ink)
                        .padding(.top, 4)
                    Text(subtitle)
                        .font(Theme.text(16))
                        .foregroundStyle(Theme.inkMuted)
                        .padding(.top, 10)
                        .fixedSize(horizontal: false, vertical: true)
                    VStack(alignment: .leading, spacing: 10) {
                        Benefit(text: "Practice in your tracks, any time")
                        Benefit(text: "Drills aimed at your blind spots")
                        Benefit(text: "Full score, calibration, history")
                    }
                    .padding(.top, 20)
                    plans
                        .padding(.top, 22)
                    if let message = pro.message {
                        Text(message)
                            .font(Theme.text(14))
                            .foregroundStyle(Theme.inkMuted)
                            .padding(.top, 12)
                    }
                }
            }
            .scrollIndicators(.hidden)

            Button(ctaTitle) {
                guard let product = pro.product(selectedID) else { return }
                Task {
                    if await pro.purchase(product) { onDone() }
                }
            }
            .buttonStyle(VetoButtonStyle(kind: .veto))
            .disabled(pro.product(selectedID) == nil || pro.isPurchasing)
            .padding(.top, 12)

            Text(legal)
                .font(Theme.text(12))
                .foregroundStyle(Theme.inkFaint)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .padding(.top, 10)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 18) {
                Button("Restore") { Task { await pro.restore(); if pro.isPro { onDone() } } }
                Link("Terms", destination: AppConfig.appleEULA)
                Link("Privacy", destination: AppConfig.privacyURL)
            }
            .font(Theme.text(13))
            .foregroundStyle(Theme.inkMuted)
            .frame(maxWidth: .infinity, minHeight: 32)
        }
        .padding(.horizontal, 20)
        .padding(.top, 8)
        .padding(.bottom, 8)
        .background(Theme.surface0.ignoresSafeArea())
        .task {
            if pro.products.isEmpty { await pro.loadProducts() }
        }
    }

    @ViewBuilder
    private var plans: some View {
        if pro.products.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                if pro.loadFailed {
                    Text("Plans couldn't load. Check your connection and try again.")
                        .font(Theme.text(15))
                        .foregroundStyle(Theme.inkMuted)
                    Button("Try again") { Task { await pro.loadProducts() } }
                        .buttonStyle(VetoButtonStyle(kind: .secondary))
                } else {
                    ProgressView().tint(Theme.inkMuted)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        } else {
            HStack(spacing: 12) {
                ForEach(pro.products, id: \.id) { product in
                    PlanCard(
                        product: product,
                        badge: pro.trialText(for: product),
                        selected: product.id == selectedID
                    ) {
                        Haptics.tap()
                        selectedID = product.id
                    }
                }
            }
        }
    }

    private var selectedProduct: Product? { pro.product(selectedID) }

    private var subtitle: String {
        if let product = selectedProduct, let trial = pro.trialText(for: product) {
            return "The Daily VETO stays free. Pro starts with \(trial); cancel before it ends and you pay nothing."
        }
        return "The Daily VETO stays free. Pro adds unlimited practice and your full score."
    }

    private var ctaTitle: String {
        if let product = selectedProduct, pro.trialText(for: product) != nil { return "Start free trial" }
        return "Subscribe"
    }

    private var legal: String {
        guard let product = selectedProduct else {
            return "Subscriptions renew automatically. Cancel in Settings at least 24 hours before renewal."
        }
        let period = product.id == ProEntitlement.yearlyID ? "a year" : "a month"
        if let trial = pro.trialText(for: product) {
            return "\(trial.capitalizedFirst), then \(product.displayPrice) \(period). Renews automatically. Cancel in Settings at least 24 hours before renewal."
        }
        return "\(product.displayPrice) \(period). Renews automatically. Cancel in Settings at least 24 hours before renewal."
    }
}

private struct Benefit: View {
    let text: String

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "checkmark")
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(Theme.veto)
            Text(text)
                .font(Theme.text(16))
                .foregroundStyle(Theme.ink)
        }
    }
}

private struct PlanCard: View {
    let product: Product
    let badge: String?
    let selected: Bool
    let action: () -> Void

    private var isYearly: Bool { product.id == ProEntitlement.yearlyID }

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 6) {
                if let badge {
                    Text(badge.uppercased())
                        .font(Theme.mono(11, bold: true))
                        .tracking(1.5)
                        .foregroundStyle(Theme.onVeto)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Theme.veto, in: RoundedRectangle(cornerRadius: 8))
                } else {
                    Color.clear.frame(height: 22)
                }
                Tag(text: isYearly ? "Annual" : "Monthly")
                Text(product.displayPrice)
                    .font(Theme.display(26, .bold, relativeTo: .title2))
                    .foregroundStyle(Theme.ink)
                    .minimumScaleFactor(0.7)
                    .lineLimit(1)
                Text(detail)
                    .font(Theme.text(13))
                    .foregroundStyle(Theme.inkMuted)
            }
            .padding(15)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.surface100, in: RoundedRectangle(cornerRadius: 22))
            .overlay(
                RoundedRectangle(cornerRadius: 22)
                    .strokeBorder(selected ? Theme.veto : Theme.controlBorder, lineWidth: selected ? 2 : 1)
            )
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private var detail: String {
        if isYearly {
            let monthly = (product.price / 12).formatted(product.priceFormatStyle)
            return "\(monthly) a month"
        }
        return "per month"
    }
}

extension String {
    var capitalizedFirst: String {
        guard let first else { return self }
        return first.uppercased() + dropFirst()
    }
}
