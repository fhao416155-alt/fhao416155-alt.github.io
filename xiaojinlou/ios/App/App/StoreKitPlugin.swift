import Foundation
import Capacitor
import StoreKit
import GameKit
import UIKit

/**
 StoreKit 2 bridge for 宵禁楼 (forked from 喵喵寻宝记's NativeStoreKit; now multi-product).

 JS name: `NativeStoreKit` (window.Capacitor.Plugins.NativeStoreKit)
 Registered in MainViewController.capacitorDidLoad() (Capacitor 8: bridge.registerPluginInstance).

 Methods
  - getProducts({ productIds })      -> { products: [{ productId, displayName, description, displayPrice, price, currencyCode }] }
  - getProduct({ productId })        -> { productId, displayName, description, displayPrice, price, currencyCode }
  - purchase({ productId })          -> { purchased: true, productId, transactionId } | { purchased:false, cancelled|pending }
  - restore()                        -> { productIds: [String], synced: Bool }  (AppStore.sync() + Transaction.currentEntitlements)
  - entitlements()                   -> { productIds: [String] }                (Transaction.currentEntitlements, no UI)
  - getEnvironment()                 -> { environment: "xcode" | "sandbox" | "production" }  (TestFlight = sandbox)
  - requestReview()                  -> { requested: Bool, reason? }  (AppStore.requestReview on iOS 16+, else SKStoreReviewController)
  - getAppVersion()                  -> { version, build }            (CFBundleShortVersionString / CFBundleVersion)
 Events
  - "entitlementChanged" { productId, active, revoked }  (Transaction.updates: Ask-to-Buy approvals, refunds, other devices)
 */
@objc(StoreKitPlugin)
public class StoreKitPlugin: CAPPlugin, CAPBridgedPlugin {
    public let identifier = "StoreKitPlugin"
    public let jsName = "NativeStoreKit"
    public let pluginMethods: [CAPPluginMethod] = [
        CAPPluginMethod(name: "getProducts", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "getProduct", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "purchase", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "restore", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "entitlements", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "getEnvironment", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "requestReview", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "getAppVersion", returnType: CAPPluginReturnPromise)
    ]

    private var updatesTask: Task<Void, Never>?

    override public func load() {
        // Apple requires a Transaction.updates listener from launch (Ask to Buy, refunds, other devices).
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

    deinit { updatesTask?.cancel() }

    private static func entitledIds() async -> [String] {
        var ids: [String] = []
        for await result in Transaction.currentEntitlements {
            if case .verified(let transaction) = result, transaction.revocationDate == nil {
                ids.append(transaction.productID)
            }
        }
        return ids
    }

    private static func describe(_ product: Product) -> [String: Any] {
        return [
            "productId": product.id,
            "displayName": product.displayName,
            "description": product.description,
            "displayPrice": product.displayPrice,
            "price": NSDecimalNumber(decimal: product.price).doubleValue,
            "currencyCode": product.priceFormatStyle.currencyCode
        ]
    }

    @objc func getProducts(_ call: CAPPluginCall) {
        let ids = (call.getArray("productIds") as? [String]) ?? []
        Task {
            do {
                let products = try await Product.products(for: ids)
                call.resolve(["products": products.map { StoreKitPlugin.describe($0) }])
            } catch {
                call.reject(error.localizedDescription, "STORE_ERROR")
            }
        }
    }

    @objc func getProduct(_ call: CAPPluginCall) {
        guard let id = call.getString("productId") else { call.reject("productId required", "BAD_ARGS"); return }
        Task {
            do {
                guard let product = try await Product.products(for: [id]).first else {
                    call.reject("Product not found: \(id)", "NOT_FOUND"); return
                }
                call.resolve(StoreKitPlugin.describe(product))
            } catch {
                call.reject(error.localizedDescription, "STORE_ERROR")
            }
        }
    }

    @objc func purchase(_ call: CAPPluginCall) {
        guard let id = call.getString("productId") else { call.reject("productId required", "BAD_ARGS"); return }
        Task {
            do {
                guard let product = try await Product.products(for: [id]).first else {
                    call.reject("Product not found: \(id)", "NOT_FOUND"); return
                }
                let result = try await product.purchase()
                switch result {
                case .success(let verification):
                    switch verification {
                    case .verified(let transaction):
                        await transaction.finish()
                        call.resolve(["purchased": true, "productId": transaction.productID, "transactionId": String(transaction.id)])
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
        Task {
            var synced = true
            do { try await AppStore.sync() } catch { synced = false }
            let ids = await StoreKitPlugin.entitledIds()
            call.resolve(["productIds": ids, "synced": synced])
        }
    }

    @objc func entitlements(_ call: CAPPluginCall) {
        Task {
            let ids = await StoreKitPlugin.entitledIds()
            call.resolve(["productIds": ids])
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

/**
 Game Center bridge for 宵禁楼 — leaderboard 「最长存活」.

 JS name: `NativeGameCenter`
  - authenticate()                           -> { authenticated: Bool }   (quiet: never shows the sign-in sheet at launch)
  - submitScore({ leaderboardId, score })    -> { submitted: Bool }       (score = integer seconds)
  - showLeaderboard({ leaderboardId })       -> { shown: Bool }           (shows the pending sign-in sheet first if needed)
 */
@objc(GameCenterPlugin)
public class GameCenterPlugin: CAPPlugin, CAPBridgedPlugin, GKGameCenterControllerDelegate {
    public let identifier = "GameCenterPlugin"
    public let jsName = "NativeGameCenter"
    public let pluginMethods: [CAPPluginMethod] = [
        CAPPluginMethod(name: "authenticate", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "submitScore", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "showLeaderboard", returnType: CAPPluginReturnPromise)
    ]

    private var pendingLoginVC: UIViewController?
    private var handlerInstalled = false
    private var waiting: [CAPPluginCall] = []

    private func installHandler() {
        if handlerInstalled { return }
        handlerInstalled = true
        GKLocalPlayer.local.authenticateHandler = { [weak self] viewController, _ in
            DispatchQueue.main.async {
                guard let self = self else { return }
                self.pendingLoginVC = viewController   // keep it; shown only when the player taps 排行榜
                let ok = GKLocalPlayer.local.isAuthenticated
                let calls = self.waiting; self.waiting = []
                for c in calls { c.resolve(["authenticated": ok]) }
            }
        }
    }

    @objc func authenticate(_ call: CAPPluginCall) {
        DispatchQueue.main.async {
            if GKLocalPlayer.local.isAuthenticated { call.resolve(["authenticated": true]); return }
            self.waiting.append(call)
            if self.handlerInstalled {
                let calls = self.waiting; self.waiting = []
                for c in calls { c.resolve(["authenticated": false]) }
            } else {
                self.installHandler()
            }
        }
    }

    @objc func submitScore(_ call: CAPPluginCall) {
        let board = call.getString("leaderboardId") ?? ""
        let score = call.getInt("score") ?? 0
        guard !board.isEmpty, score > 0 else { call.resolve(["submitted": false]); return }
        guard GKLocalPlayer.local.isAuthenticated else { call.resolve(["submitted": false, "reason": "notAuthenticated"]); return }
        GKLeaderboard.submitScore(score, context: 0, player: GKLocalPlayer.local, leaderboardIDs: [board]) { error in
            if let error = error { call.resolve(["submitted": false, "error": error.localizedDescription]) }
            else { call.resolve(["submitted": true]) }
        }
    }

    @objc func showLeaderboard(_ call: CAPPluginCall) {
        let board = call.getString("leaderboardId") ?? ""
        DispatchQueue.main.async {
            guard let presenter = self.bridge?.viewController else { call.resolve(["shown": false]); return }
            if !GKLocalPlayer.local.isAuthenticated {
                if let login = self.pendingLoginVC {
                    self.pendingLoginVC = nil
                    presenter.present(login, animated: true)
                    call.resolve(["shown": true, "signIn": true])
                } else {
                    self.installHandler()
                    call.resolve(["shown": false, "reason": "notAuthenticated"])
                }
                return
            }
            let vc: GKGameCenterViewController
            if board.isEmpty {
                vc = GKGameCenterViewController(state: .leaderboards)
            } else {
                vc = GKGameCenterViewController(leaderboardID: board, playerScope: .global, timeScope: .allTime)
            }
            vc.gameCenterDelegate = self
            presenter.present(vc, animated: true)
            call.resolve(["shown": true])
        }
    }

    public func gameCenterViewControllerDidFinish(_ gameCenterViewController: GKGameCenterViewController) {
        gameCenterViewController.dismiss(animated: true)
    }
}
