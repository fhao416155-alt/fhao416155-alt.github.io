import Foundation
import StoreKit

#if canImport(UIKit)
import UIKit
#endif

/// StoreKit 2 wrapper — same surface as 喵喵爱记账 LedgerNative store* methods.
@MainActor
final class StoreKitService {
    static let shared = StoreKitService()

    private(set) var product: Product?
    private var updatesTask: Task<Void, Never>?

    var onEntitlementChanged: ((StoreEntitlementInfo) -> Void)?

    func start() {
        guard updatesTask == nil else { return }
        updatesTask = Task { [weak self] in
            for await _ in Transaction.updates {
                await self?.refreshEntitlement()
            }
        }
        Task { await loadProduct(); await refreshEntitlement() }
    }

    func loadProduct() async {
        do {
            let list = try await Product.products(for: [SubscriptionProduct.monthlyID])
            product = list.first
        } catch {
            product = nil
        }
    }

    struct ProductDisplay {
        var id: String
        var displayPrice: String
        var price: Decimal
        var currencyCode: String
        var introEligible: Bool
        var introFreeDays: Int?
    }

    func productDisplay() async -> ProductDisplay? {
        if product == nil { await loadProduct() }
        guard let p = product else { return nil }
        var introEligible = false
        var introDays: Int?
        if let sub = p.subscription {
            introEligible = await sub.isEligibleForIntroOffer
            if let intro = sub.introductoryOffer, intro.paymentMode == .freeTrial {
                introDays = days(of: intro.period)
            }
        }
        return ProductDisplay(
            id: p.id,
            displayPrice: p.displayPrice,
            price: p.price,
            currencyCode: p.priceFormatStyle.currencyCode ?? "JPY",
            introEligible: introEligible,
            introFreeDays: introDays
        )
    }

    @discardableResult
    func purchase() async throws -> StoreEntitlementInfo {
        if product == nil { await loadProduct() }
        guard let p = product else { throw StoreError.noProduct }
        let result = try await p.purchase()
        switch result {
        case .success(let verification):
            let tx = try checkVerified(verification)
            await tx.finish()
            let info = await currentEntitlement()
            onEntitlementChanged?(info)
            return info
        case .userCancelled:
            throw StoreError.cancelled
        case .pending:
            throw StoreError.pending
        @unknown default:
            throw StoreError.unknown
        }
    }

    /// Promotional offer purchase (invite reward). Signature must come from the invite server.
    /// Without a valid Apple signature StoreKit refuses — never grants a free month locally.
    @discardableResult
    func purchaseOffer(offerID: String, keyID: String, nonce: UUID, signature: Data, timestamp: Int) async throws -> StoreEntitlementInfo {
        if product == nil { await loadProduct() }
        guard let p = product else { throw StoreError.noProduct }
        let option = Product.PurchaseOption.promotionalOffer(
            offerID: offerID,
            keyID: keyID,
            nonce: nonce,
            signature: signature,
            timestamp: timestamp
        )
        let result = try await p.purchase(options: [option])
        switch result {
        case .success(let verification):
            let tx = try checkVerified(verification)
            await tx.finish()
            let info = await currentEntitlement()
            onEntitlementChanged?(info)
            return info
        case .userCancelled:
            throw StoreError.cancelled
        case .pending:
            throw StoreError.pending
        @unknown default:
            throw StoreError.unknown
        }
    }

    @discardableResult
    func restore() async throws -> StoreEntitlementInfo {
        try await AppStore.sync()
        let info = await currentEntitlement()
        onEntitlementChanged?(info)
        return info
    }

    func refreshEntitlement() async {
        let info = await currentEntitlement()
        onEntitlementChanged?(info)
    }

    func currentEntitlement() async -> StoreEntitlementInfo {
        var latestTx: Transaction?
        var latestJWS: String?

        for await verification in Transaction.currentEntitlements {
            guard case .verified(let tx) = verification else { continue }
            if tx.productID != SubscriptionProduct.monthlyID { continue }
            if latestTx == nil || tx.purchaseDate > latestTx!.purchaseDate {
                latestTx = tx
                latestJWS = verification.jwsRepresentation
            }
        }

        let resolvedProduct: Product?
        if let product {
            resolvedProduct = product
        } else {
            resolvedProduct = (try? await Product.products(for: [SubscriptionProduct.monthlyID]))?.first
        }
        if let p = resolvedProduct,
           let statuses = try? await p.subscription?.status {
            for st in statuses {
                guard case .verified(let renewal) = st.renewalInfo,
                      case .verified(let tx) = st.transaction else { continue }
                if tx.productID != SubscriptionProduct.monthlyID { continue }
                let state: String
                switch st.state {
                case .subscribed: state = "subscribed"
                case .inGracePeriod: state = "grace"
                case .inBillingRetryPeriod: state = "retry"
                case .expired: state = "expired"
                case .revoked: state = "revoked"
                default: state = "subscribed"
                }
                let isTrial = (tx.offerType == .introductory)
                let willRenew = renewal.willAutoRenew
                let exp = tx.expirationDate?.timeIntervalSince1970 ?? 0
                let grace = renewal.gracePeriodExpirationDate?.timeIntervalSince1970 ?? 0
                let entitled = (st.state == .subscribed || st.state == .inGracePeriod)
                return StoreEntitlementInfo(
                    entitled: entitled,
                    state: state,
                    expiresAt: exp,
                    graceUntil: grace,
                    isTrial: isTrial,
                    willRenew: willRenew,
                    signedTransaction: latestJWS
                )
            }
        }

        if let tx = latestTx {
            let isTrial = (tx.offerType == .introductory)
            let exp = tx.expirationDate?.timeIntervalSince1970 ?? 0
            let revoked = tx.revocationDate != nil
            let stillValid = !revoked && (tx.expirationDate.map { $0 > Date() } ?? true)
            return StoreEntitlementInfo(
                entitled: stillValid,
                state: revoked ? "revoked" : "subscribed",
                expiresAt: exp,
                graceUntil: 0,
                isTrial: isTrial,
                willRenew: true,
                signedTransaction: latestJWS
            )
        }

        return StoreEntitlementInfo(
            entitled: false, state: "none", expiresAt: 0, graceUntil: 0,
            isTrial: false, willRenew: false, signedTransaction: nil
        )
    }

    func openManageSubscriptions() async {
        #if canImport(UIKit)
        guard let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene else { return }
        try? await AppStore.showManageSubscriptions(in: scene)
        #endif
    }

    private func checkVerified<T>(_ result: VerificationResult<T>) throws -> T {
        switch result {
        case .unverified(_, let error): throw error
        case .verified(let safe): return safe
        }
    }

    private func days(of period: Product.SubscriptionPeriod) -> Int {
        switch period.unit {
        case .day: return period.value
        case .week: return period.value * 7
        case .month: return period.value * 30
        case .year: return period.value * 365
        @unknown default: return period.value
        }
    }

    enum StoreError: LocalizedError {
        case noProduct, cancelled, pending, unknown
        var errorDescription: String? {
            switch self {
            case .noProduct: return "no_product"
            case .cancelled: return "cancelled"
            case .pending: return "pending"
            case .unknown: return "unknown"
            }
        }
    }
}
