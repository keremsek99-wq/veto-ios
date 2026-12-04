import Foundation
import StoreKit

/// VETO Pro, StoreKit 2. Same shape as Serum's and Above Water's entitlement.
@MainActor
final class ProEntitlement: ObservableObject {
    static let shared = ProEntitlement()

    nonisolated static let yearlyID = "veto.pro.yearly"
    nonisolated static let monthlyID = "veto.pro.monthly"
    nonisolated static let productIDs = [yearlyID, monthlyID]

    @Published private(set) var purchased = false
    @Published private(set) var products: [Product] = []
    @Published private(set) var trialEligible: [String: Bool] = [:]
    @Published private(set) var isPurchasing = false
    @Published private(set) var loadFailed = false
    @Published var message: String?

    private var updates: Task<Void, Never>?

    var isPro: Bool {
        #if DEBUG
        if UserDefaults.standard.bool(forKey: "proOverride") { return true }
        #endif
        return purchased
    }

    func start() async {
        if updates == nil {
            updates = Task { [weak self] in
                for await result in Transaction.updates {
                    if case .verified(let transaction) = result { await transaction.finish() }
                    await self?.refreshEntitlement()
                }
            }
        }
        await refreshEntitlement()
    }

    func loadProducts() async {
        do {
            let loaded = try await Product.products(for: Self.productIDs)
            products = loaded.sorted {
                (Self.productIDs.firstIndex(of: $0.id) ?? .max) < (Self.productIDs.firstIndex(of: $1.id) ?? .max)
            }
            var eligibility: [String: Bool] = [:]
            for product in products {
                if let subscription = product.subscription, subscription.introductoryOffer != nil {
                    eligibility[product.id] = await subscription.isEligibleForIntroOffer
                }
            }
            trialEligible = eligibility
            loadFailed = products.isEmpty
        } catch {
            loadFailed = true
        }
    }

    func product(_ id: String) -> Product? {
        products.first { $0.id == id }
    }

    /// "14 days free" when the user can still take the intro offer, else nil.
    func trialText(for product: Product) -> String? {
        guard trialEligible[product.id] == true,
              let offer = product.subscription?.introductoryOffer,
              offer.paymentMode == .freeTrial else { return nil }
        let value = offer.period.value
        let days: Int
        switch offer.period.unit {
        case .day: days = value
        case .week: days = value * 7
        case .month: return value == 1 ? "1 month free" : "\(value) months free"
        case .year: return value == 1 ? "1 year free" : "\(value) years free"
        @unknown default: return nil
        }
        return "\(days) days free"
    }

    func purchase(_ product: Product) async -> Bool {
        guard !isPurchasing else { return false }
        isPurchasing = true
        defer { isPurchasing = false }
        do {
            let result = try await product.purchase()
            switch result {
            case .success(let verification):
                if case .verified(let transaction) = verification {
                    await transaction.finish()
                    await refreshEntitlement()
                    message = purchased ? nil : "We couldn't verify the purchase."
                } else {
                    message = "We couldn't verify the purchase."
                }
            case .pending:
                message = "The purchase is waiting for approval."
            case .userCancelled:
                message = nil
            @unknown default:
                message = nil
            }
        } catch {
            message = "The purchase didn't go through."
        }
        return purchased
    }

    func restore() async {
        do {
            try await AppStore.sync()
            await refreshEntitlement()
            message = purchased ? "Purchases restored." : "No purchases to restore."
        } catch {
            message = "Restore didn't go through."
        }
    }

    func refreshEntitlement() async {
        var active = false
        for await result in Transaction.currentEntitlements {
            if case .verified(let transaction) = result,
               Self.grants(productID: transaction.productID, revocationDate: transaction.revocationDate,
                           expirationDate: transaction.expirationDate, now: .now) {
                active = true
            }
        }
        purchased = active
    }

    nonisolated static func grants(productID: String, revocationDate: Date?, expirationDate: Date?, now: Date) -> Bool {
        guard productIDs.contains(productID), revocationDate == nil else { return false }
        if let expirationDate { return expirationDate > now }
        return true
    }
}
