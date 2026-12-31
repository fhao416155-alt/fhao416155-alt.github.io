import Foundation
import Capacitor
import Security
import StoreKit
import UIKit
import AudioToolbox

/// (auto-renewable subscription edition)
/// Small native helper for the voice ledger:
///  - Keychain string storage (survives app deletion / reinstall) for the free-trial start time
///  - StoreKit 2: load product (localized price), purchase, restore, entitlement check (works offline)
/// JS: Capacitor.Plugins.LedgerNative.*
@objc(LedgerNative)
public class LedgerNative: CAPPlugin, CAPBridgedPlugin {
    public let identifier = "LedgerNative"
    public let jsName = "LedgerNative"
    public let pluginMethods: [CAPPluginMethod] = [
        CAPPluginMethod(name: "keychainGet", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "keychainSet", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "storeProducts", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "storePurchase", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "storePurchaseOffer", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "storeRestore", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "storeEntitlement", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "storeManage", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "requestReview", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "vibrateFor", returnType: CAPPluginReturnPromise)
    ]

    private static let service = "com.fhao.voiceledger.trial"
    private var updatesTask: Task<Void, Never>?

    // MARK: lifecycle — keep listening for transactions finished outside the app (Ask to Buy, refunds, other devices)
    override public func load() {
        if #available(iOS 15.0, *) {
            updatesTask = Task { [weak self] in
                for await result in Transaction.updates {
                    if case .verified(let t) = result {
                        await t.finish()
                        if let me = self {
                            var info = await me.subscriptionInfo(t.productID)
                            if t.revocationDate != nil { info["entitled"] = false; info["state"] = "revoked" }
                            me.notifyListeners("entitlementChanged", data: info)
                        }
                    }
                }
            }
        }
    }

    deinit { updatesTask?.cancel() }

    // MARK: 前台提醒震动 — 约 5 秒内每 0.7 秒震一下（系统单次震动约 0.4 秒）。
    // 只在 App 前台有效；后台/锁屏时本地通知的震动由 iOS 系统决定，App 无法改时长或节奏。
    private var vibrateTimer: Timer?

    @objc func vibrateFor(_ call: CAPPluginCall) {
        let ms = max(0, min(call.getInt("durationMs") ?? 5000, 10000))
        DispatchQueue.main.async { [weak self] in
            guard let me = self else { return }
            me.vibrateTimer?.invalidate()
            let end = Date().addingTimeInterval(Double(ms) / 1000.0 - 0.3)
            AudioServicesPlaySystemSound(kSystemSoundID_Vibrate)
            me.vibrateTimer = Timer.scheduledTimer(withTimeInterval: 0.7, repeats: true) { [weak me] t in
                if Date() >= end {
                    t.invalidate()
                    me?.vibrateTimer = nil
                    return
                }
                AudioServicesPlaySystemSound(kSystemSoundID_Vibrate)
            }
        }
        call.resolve()
    }

    // MARK: Keychain
    private func baseQuery(_ key: String) -> [String: Any] {
        return [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: LedgerNative.service,
            kSecAttrAccount as String: key
        ]
    }

    @objc func keychainGet(_ call: CAPPluginCall) {
        guard let key = call.getString("key"), !key.isEmpty else { call.reject("key is required"); return }
        var q = baseQuery(key)
        q[kSecReturnData as String] = true
        q[kSecMatchLimit as String] = kSecMatchLimitOne
        var out: AnyObject?
        let status = SecItemCopyMatching(q as CFDictionary, &out)
        if status == errSecSuccess, let data = out as? Data, let s = String(data: data, encoding: .utf8) {
            call.resolve(["value": s])
        } else {
            call.resolve([:])   // not found → no "value"
        }
    }

    @objc func keychainSet(_ call: CAPPluginCall) {
        guard let key = call.getString("key"), !key.isEmpty else { call.reject("key is required"); return }
        guard let value = call.getString("value"), let data = value.data(using: .utf8) else { call.reject("value is required"); return }
        SecItemDelete(baseQuery(key) as CFDictionary)
        var add = baseQuery(key)
        add[kSecValueData as String] = data
        add[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock
        let status = SecItemAdd(add as CFDictionary, nil)
        if status == errSecSuccess { call.resolve() } else { call.reject("keychain write failed (\(status))") }
    }

    // MARK: StoreKit 2 (auto-renewable subscription)
    @available(iOS 15.0, *)
    private func days(of p: Product.SubscriptionPeriod) -> Int {
        switch p.unit {
        case .day: return p.value
        case .week: return 7 * p.value
        case .month: return 30 * p.value
        case .year: return 365 * p.value
        @unknown default: return p.value
        }
    }

    /// Everything JS needs about the subscription: entitled?, state, expiry (ms), trial?, will renew?, grace end (ms)
    @available(iOS 15.0, *)
    fileprivate func subscriptionInfo(_ id: String) async -> [String: Any] {
        var entitled = false
        var state = "none"
        var expires: Date? = nil
        var isTrial = false
        var willRenew = true
        var grace: Date? = nil
        var signedTx: String? = nil

        // 1) currentEntitlements: works offline, verified by StoreKit
        var best: Transaction? = nil
        var bestJWS: String? = nil
        for await result in Transaction.currentEntitlements {
            if case .verified(let t) = result, t.productID == id, t.revocationDate == nil {
                if best == nil || (t.expirationDate ?? .distantFuture) > (best!.expirationDate ?? .distantFuture) { best = t; bestJWS = result.jwsRepresentation }
            }
        }
        if let t = best {
            expires = t.expirationDate
            isTrial = (t.offerType == .introductory)
            signedTx = bestJWS
            if (t.expirationDate ?? .distantFuture) > Date() { entitled = true; state = "subscribed" }
        }

        // 2) subscription status (needs the product; adds renewal / grace / billing-retry info when reachable)
        if let product = try? await Product.products(for: [id]).first, let sub = product.subscription,
           let statuses = try? await sub.status, let st = statuses.first {
            if st.state == .subscribed { state = "subscribed"; entitled = true }
            else if st.state == .inGracePeriod { state = "grace"; entitled = true }
            else if st.state == .inBillingRetryPeriod { state = "retry"; entitled = false }
            else if st.state == .revoked { state = "revoked"; entitled = false }
            else if st.state == .expired { state = "expired"; entitled = false }
            if case .verified(let r) = st.renewalInfo {
                willRenew = r.willAutoRenew
                if #available(iOS 16.4, *) { grace = r.gracePeriodExpirationDate }
            }
            if case .verified(let t) = st.transaction {
                if let e = t.expirationDate { expires = e }
                isTrial = (t.offerType == .introductory)
            }
            if state == "grace" && grace == nil, let e = expires { grace = e.addingTimeInterval(16 * 86400) }
        }

        var out: [String: Any] = [
            "productId": id, "entitled": entitled, "state": state,
            "isTrial": isTrial, "willRenew": willRenew
        ]
        if let e = expires { out["expiresAt"] = e.timeIntervalSince1970 * 1000 }
        if let g = grace { out["graceUntil"] = g.timeIntervalSince1970 * 1000 }
        // StoreKit-signed JWS of the newest entitlement transaction: the invite server verifies it (Apple cert chain) to learn who the caller is.
        if let j = signedTx { out["signedTransaction"] = j }
        return out
    }

    @objc func storeProducts(_ call: CAPPluginCall) {
        guard #available(iOS 15.0, *) else { call.reject("StoreKit 2 needs iOS 15"); return }
        let ids = call.getArray("ids", String.self) ?? []
        Task {
            do {
                let products = try await Product.products(for: ids)
                var list: [[String: Any]] = []
                for p in products {
                    var item: [String: Any] = [
                        "id": p.id,
                        "displayName": p.displayName,
                        "displayPrice": p.displayPrice,
                        "price": NSDecimalNumber(decimal: p.price).stringValue,
                        "currencyCode": p.priceFormatStyle.currencyCode
                    ]
                    if let sub = p.subscription {
                        item["periodUnit"] = "\(sub.subscriptionPeriod.unit)"
                        item["periodValue"] = sub.subscriptionPeriod.value
                        let eligible = await sub.isEligibleForIntroOffer
                        item["introEligible"] = eligible
                        if let intro = sub.introductoryOffer, intro.paymentMode == .freeTrial {
                            item["introFreeDays"] = self.days(of: intro.period)
                        }
                    }
                    list.append(item)
                }
                call.resolve(["products": list])
            } catch {
                call.reject("products failed: \(error.localizedDescription)")
            }
        }
    }

    @objc func storePurchase(_ call: CAPPluginCall) {
        guard #available(iOS 15.0, *) else { call.reject("StoreKit 2 needs iOS 15"); return }
        guard let id = call.getString("id"), !id.isEmpty else { call.reject("id is required"); return }
        Task {
            do {
                guard let product = try await Product.products(for: [id]).first else {
                    call.reject("product not found")
                    return
                }
                let result = try await product.purchase()
                switch result {
                case .success(let verification):
                    switch verification {
                    case .verified(let t):
                        await t.finish()
                        var info = await self.subscriptionInfo(id)
                        if t.revocationDate == nil, (t.expirationDate ?? .distantFuture) > Date() {
                            info["entitled"] = true
                            if (info["state"] as? String) == "none" { info["state"] = "subscribed" }
                            if info["expiresAt"] == nil, let e = t.expirationDate { info["expiresAt"] = e.timeIntervalSince1970 * 1000 }
                        }
                        info["status"] = "success"
                        call.resolve(info)
                    case .unverified:
                        call.reject("purchase could not be verified")
                    }
                case .userCancelled:
                    call.resolve(["status": "cancelled", "entitled": false])
                case .pending:
                    call.resolve(["status": "pending", "entitled": false])
                @unknown default:
                    call.reject("unknown purchase result")
                }
            } catch {
                call.reject("purchase failed: \(error.localizedDescription)")
            }
        }
    }

    /// Buys the monthly subscription with a SIGNED promotional offer (invite reward: 1 month free).
    /// The signature comes from the invite server (needs the In-App Purchase key). JS only calls this when the server returned a signed offer;
    /// without a signature StoreKit refuses the offer, so this can never grant anything locally.
    @objc func storePurchaseOffer(_ call: CAPPluginCall) {
        guard #available(iOS 15.0, *) else { call.reject("StoreKit 2 needs iOS 15"); return }
        guard let id = call.getString("id"), !id.isEmpty,
              let offerID = call.getString("offerID"), !offerID.isEmpty,
              let keyID = call.getString("keyID"), !keyID.isEmpty,
              let nonceStr = call.getString("nonce"), let nonce = UUID(uuidString: nonceStr),
              let sigB64 = call.getString("signature"), let sig = Data(base64Encoded: sigB64),
              let ts = call.getDouble("timestamp") else { call.reject("offerID, keyID, nonce, signature and timestamp are required"); return }
        Task {
            do {
                guard let product = try await Product.products(for: [id]).first else { call.reject("product not found"); return }
                let option = Product.PurchaseOption.promotionalOffer(offerID: offerID, keyID: keyID, nonce: nonce, signature: sig, timestamp: Int(ts))
                let result = try await product.purchase(options: [option])
                switch result {
                case .success(let verification):
                    switch verification {
                    case .verified(let t):
                        await t.finish()
                        var info = await self.subscriptionInfo(id)
                        info["status"] = "success"
                        call.resolve(info)
                    case .unverified:
                        call.reject("purchase could not be verified")
                    }
                case .userCancelled:
                    call.resolve(["status": "cancelled", "entitled": false])
                case .pending:
                    call.resolve(["status": "pending", "entitled": false])
                @unknown default:
                    call.reject("unknown purchase result")
                }
            } catch {
                call.reject("offer purchase failed: \(error.localizedDescription)")
            }
        }
    }

    @objc func storeEntitlement(_ call: CAPPluginCall) {
        guard #available(iOS 15.0, *) else { call.reject("StoreKit 2 needs iOS 15"); return }
        guard let id = call.getString("id"), !id.isEmpty else { call.reject("id is required"); return }
        Task { call.resolve(await self.subscriptionInfo(id)) }
    }

    @objc func storeRestore(_ call: CAPPluginCall) {
        guard #available(iOS 15.0, *) else { call.reject("StoreKit 2 needs iOS 15"); return }
        guard let id = call.getString("id"), !id.isEmpty else { call.reject("id is required"); return }
        Task {
            do {
                try await AppStore.sync()
            } catch {
                let info = await self.subscriptionInfo(id)
                if (info["entitled"] as? Bool) == true { call.resolve(info); return }
                call.reject("restore failed: \(error.localizedDescription)")
                return
            }
            call.resolve(await self.subscriptionInfo(id))
        }
    }

    /// Opens Apple's subscription management sheet (cancel / change) — falls back to the App Store subscriptions page.
    @objc func storeManage(_ call: CAPPluginCall) {
        Task { @MainActor in
            if #available(iOS 15.0, *),
               let scene = UIApplication.shared.connectedScenes.first(where: { $0 is UIWindowScene }) as? UIWindowScene {
                do {
                    try await AppStore.showManageSubscriptions(in: scene)
                    call.resolve()
                    return
                } catch {}
            }
            if let url = URL(string: "https://apps.apple.com/account/subscriptions") {
                UIApplication.shared.open(url, options: [:], completionHandler: nil)
                call.resolve()
            } else {
                call.reject("cannot open subscription management")
            }
        }
    }

    /// Native in-app rating dialog (JS decides WHEN: calendar day 2/4/6, after a saved expense).
    /// Apple may silently no-op (about 3 times a year) and never shows this UI in TestFlight.
    @objc func requestReview(_ call: CAPPluginCall) {
        DispatchQueue.main.async {
            let scene = self.bridge?.viewController?.view.window?.windowScene
                ?? UIApplication.shared.connectedScenes
                    .compactMap({ $0 as? UIWindowScene })
                    .first(where: { $0.activationState == .foregroundActive })
            guard let scene else {
                call.resolve(["requested": false, "reason": "no-scene"])
                return
            }
            if #available(iOS 16.0, *) {
                AppStore.requestReview(in: scene)
            } else {
                SKStoreReviewController.requestReview(in: scene)
            }
            call.resolve(["requested": true])
        }
    }
}
