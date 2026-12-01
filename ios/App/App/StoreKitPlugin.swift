import Foundation
import UIKit
import Capacitor
import StoreKit

/**
 StoreKit 2 bridge for にゃんにゃん宝さがし / 喵喵寻宝记 / Meow Treasure Hunt.

 JS name: `NativeStoreKit` (window.Capacitor.Plugins.NativeStoreKit)
 Registered in MainViewController.capacitorDidLoad() (Capacitor 8: bridge.registerPluginInstance).

 Methods
  - getProduct({ productId })        -> { productId, displayName, description, displayPrice, price, currencyCode }
  - purchase({ productId })          -> { purchased: true, productId, transactionId } | { purchased:false, cancelled|pending }
  - restore({ productId? })          -> { active: Bool, synced: Bool }   (AppStore.sync() + Transaction.currentEntitlements)
  - checkEntitlement({ productId })  -> { active: Bool }                 (Transaction.currentEntitlements, no UI)
  - getEnvironment()                 -> { environment: "xcode" | "sandbox" | "production" }  (TestFlight = sandbox)
  - requestReview()                  -> { requested: Bool, reason? }  (SKStoreReviewController / AppStore.requestReview)
  - getAppVersion()                  -> { version, build }            (CFBundleShortVersionString / CFBundleVersion)
 Events
  - "entitlementChanged" { productId, active, revoked }  (from Transaction.updates: Ask-to-Buy approvals, refunds, other devices)
 */
@objc(StoreKitPlugin)
public class StoreKitPlugin: CAPPlugin, CAPBridgedPlugin {
    public let identifier = "StoreKitPlugin"
    public let jsName = "NativeStoreKit"
    public let pluginMethods: [CAPPluginMethod] = [
        CAPPluginMethod(name: "getProduct", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "purchase", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "restore", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "checkEntitlement", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "getEnvironment", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "requestReview", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "getAppVersion", returnType: CAPPluginReturnPromise)
    ]

    static let defaultProductId = "com.fhao.meowtreasurehunt.noads"
    private var updatesTask: Task<Void, Never>?

    override public func load() {
        // Listen for transactions that finish outside of purchase() (Ask to Buy, refunds,
        // purchases on another device, interrupted purchases). Apple requires this listener
        // to be running from launch.
        updatesTask = Task.detached(priority: .background) { [weak self] in
            for await result in Transaction.updates {
                guard case .verified(let transaction) = result else { continue }
                await transaction.finish()
                self?.notifyListeners("entitlementChanged", data: [
                    "productId": transaction.productID,
                    "active": transaction.revocationDate == nil,
                    "revoked": transaction.revocationDate != nil
                ])
            }
        }
    }

    deinit {
        updatesTask?.cancel()
    }

    private func productId(_ call: CAPPluginCall) -> String {
        return call.getString("productId") ?? StoreKitPlugin.defaultProductId
    }

    private static func isEntitled(_ productId: String) async -> Bool {
        for await result in Transaction.currentEntitlements {
            if case .verified(let transaction) = result,
               transaction.productID == productId,
               transaction.revocationDate == nil {
                return true
            }
        }
        return false
    }

    @objc func getProduct(_ call: CAPPluginCall) {
        let id = productId(call)
        Task {
            do {
                guard let product = try await Product.products(for: [id]).first else {
                    call.reject("Product not found: \(id)", "NOT_FOUND")
                    return
                }
                call.resolve([
                    "productId": product.id,
                    "displayName": product.displayName,
                    "description": product.description,
                    "displayPrice": product.displayPrice,
                    "price": NSDecimalNumber(decimal: product.price).doubleValue,
                    "currencyCode": product.priceFormatStyle.currencyCode
                ])
            } catch {
                call.reject(error.localizedDescription, "STORE_ERROR")
            }
        }
    }

    @objc func purchase(_ call: CAPPluginCall) {
        let id = productId(call)
        Task {
            do {
                guard let product = try await Product.products(for: [id]).first else {
                    call.reject("Product not found: \(id)", "NOT_FOUND")
                    return
                }
                let result = try await product.purchase()
                switch result {
                case .success(let verification):
                    switch verification {
                    case .verified(let transaction):
                        // JWS signature verified by StoreKit 2 -> deliver, then finish.
                        await transaction.finish()
                        call.resolve([
                            "purchased": true,
                            "productId": transaction.productID,
                            "transactionId": String(transaction.id)
                        ])
                    case .unverified(_, let error):
                        call.reject("Purchase could not be verified: \(error.localizedDescription)", "UNVERIFIED")
                    }
                case .userCancelled:
                    call.resolve(["purchased": false, "cancelled": true])
                case .pending:
                    call.resolve(["purchased": false, "pending": true])
                @unknown default:
                    call.resolve(["purchased": false])
                }
            } catch {
                call.reject(error.localizedDescription, "PURCHASE_FAILED")
            }
        }
    }

    @objc func restore(_ call: CAPPluginCall) {
        let id = productId(call)
        Task {
            var synced = true
            var syncError: String?
            do {
                try await AppStore.sync()
            } catch {
                // User cancelled the App Store sign-in sheet or the network failed;
                // still report whatever entitlements are cached on the device.
                synced = false
                syncError = error.localizedDescription
            }
            let active = await StoreKitPlugin.isEntitled(id)
            var data: [String: Any] = ["active": active, "synced": synced, "productId": id]
            if let syncError = syncError { data["error"] = syncError }
            call.resolve(data)
        }
    }

    @objc func checkEntitlement(_ call: CAPPluginCall) {
        let id = productId(call)
        Task {
            let active = await StoreKitPlugin.isEntitled(id)
            call.resolve(["active": active, "productId": id])
        }
    }

    @objc func getEnvironment(_ call: CAPPluginCall) {
        #if DEBUG
        call.resolve(["environment": "xcode"])
        #else
        // TestFlight and App Review builds carry a sandbox receipt.
        let isSandbox = Bundle.main.appStoreReceiptURL?.lastPathComponent == "sandboxReceipt"
        call.resolve(["environment": isSandbox ? "sandbox" : "production"])
        #endif
    }

    /// Native in-app rating dialog. Apple may silently no-op (about 3 times a year)
    /// and never shows this UI in TestFlight; in a development build it usually appears.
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

    @objc func getAppVersion(_ call: CAPPluginCall) {
        let info = Bundle.main.infoDictionary
        let version = (info?["CFBundleShortVersionString"] as? String) ?? ""
        let build = (info?["CFBundleVersion"] as? String) ?? ""
        call.resolve(["version": version, "build": build])
    }
}
