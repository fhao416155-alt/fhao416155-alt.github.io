import Combine
import Foundation
import StoreKit

/// App-wide subscription gate. Same behaviour as 喵喵爱记账 access + paywall.
@MainActor
final class SubscriptionManager: ObservableObject {
    static let shared = SubscriptionManager()

    @Published private(set) var status: AccessStatus = AccessStatus(
        state: .none, locked: true, expiresAt: nil, isTrial: false, willRenew: false, msLeft: 0
    )
    @Published private(set) var productDisplay: StoreKitService.ProductDisplay?
    @Published private(set) var isBusy = false
    @Published var showPaywall = false
    @Published var paywallMessage: String?

    let access = SubscriptionAccess()
    private let store = StoreKitService.shared
    private var started = false

    /// Creating new photos / journal / tickets / wishlist needs trial or subscription.
    var canCreateContent: Bool {
        if UITestLaunch.forceLocked { return false }
        if UITestLaunch.requestsDemoData { return true }
        return access.canCreateContent
    }

    var isPaidSubscriber: Bool {
        // Invite unlocks only after a real paid charge (not during free trial) — same as voiceledger.
        let s = status
        return !s.locked && !s.isTrial && (s.state == .active || s.state == .cancelled || s.state == .grace)
    }

    func start() {
        guard !started else { return }
        started = true
        access.initSync()
        refreshPublished()

        if UITestLaunch.forceLocked {
            access.setDebugExpire(true)
            refreshPublished()
            return
        }
        // A previous screenshot launch may have left the debug expiry saved.
        access.setDebugExpire(false)
        if UITestLaunch.requestsDemoData {
            // Keep other screenshot tests able to capture / save.
            refreshPublished()
            return
        }

        store.onEntitlementChanged = { [weak self] info in
            Task { @MainActor in
                self?.access.apply(info)
                self?.refreshPublished()
            }
        }
        store.start()
        Task {
            productDisplay = await store.productDisplay()
            await store.refreshEntitlement()
            refreshPublished()
        }
    }

    func refreshPublished() {
        status = access.status()
        // When demo UITest bypasses lock for content, still report status for settings UI.
        if UITestLaunch.forceLocked {
            status = AccessStatus(state: .expired, locked: true, expiresAt: nil, isTrial: false, willRenew: false, msLeft: 0)
        }
    }

    func requireCreateAccess() -> Bool {
        if canCreateContent { return true }
        paywallMessage = nil
        showPaywall = true
        return false
    }

    func purchase() async {
        guard !isBusy else { return }
        isBusy = true
        paywallMessage = nil
        defer { isBusy = false }
        do {
            if productDisplay == nil { productDisplay = await store.productDisplay() }
            let info = try await store.purchase()
            access.apply(info)
            refreshPublished()
            productDisplay = await store.productDisplay()
            if !status.locked {
                showPaywall = false
            }
        } catch StoreKitService.StoreError.cancelled {
            // user cancelled — silent
        } catch StoreKitService.StoreError.noProduct {
            paywallMessage = L10n.pwNoProduct
            await store.loadProduct()
            productDisplay = await store.productDisplay()
        } catch {
            paywallMessage = L10n.pwErr
        }
    }

    func restore() async {
        guard !isBusy else { return }
        isBusy = true
        paywallMessage = nil
        defer { isBusy = false }
        do {
            let info = try await store.restore()
            access.apply(info)
            refreshPublished()
            if status.locked {
                paywallMessage = L10n.pwRestoreNone
            } else {
                paywallMessage = L10n.pwRestoreOk
                showPaywall = false
            }
        } catch {
            paywallMessage = L10n.pwRestoreErr
        }
    }

    func manage() async {
        await store.openManageSubscriptions()
    }

    func reloadProduct() async {
        await store.loadProduct()
        productDisplay = await store.productDisplay()
    }

    func signedTransaction() async -> String? {
        let info = await store.currentEntitlement()
        return info.signedTransaction
    }

    func purchaseOffer(offerID: String, keyID: String, nonce: UUID, signature: Data, timestamp: Int) async throws {
        let info = try await store.purchaseOffer(
            offerID: offerID, keyID: keyID, nonce: nonce, signature: signature, timestamp: timestamp
        )
        access.apply(info)
        refreshPublished()
    }
}
