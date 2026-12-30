import Foundation

/// Invite / referral free-month client.
/// Rules match 喵喵爱记账 invite_server PLAN: server decides everything.
/// App never grants a free month locally. `purchaseEnabled` stays false until
/// a dedicated ぽらねこ旅 invite worker + Apple promotional offer + IAP key exist.
enum PoranekoInviteConfig {
    /// Separate from voiceledger — do NOT reuse 喵喵爱记账 product IDs or its worker until a poraneko worker is deployed.
    /// Leave empty until Cloudflare worker for poraneko is live.
    static let baseURL: String = "https://poraneko-invite.fhao416155.workers.dev"
    /// Must stay false until promotional offer signing works end-to-end for this app.
    static let purchaseEnabled: Bool = false
    static let inviteRewardsMax = 3
}

struct InviteServerStatus: Equatable {
    var unlocked: Bool
    var code: String?
    var canEnterCode: Bool
    var enterCodeWindowEndsAt: TimeInterval?
    var inviteRewardsUsed: Int
    var inviteRewardsMax: Int
    var freeMonthsQueued: Int
    var freeUntil: TimeInterval?
    var alreadyReferred: Bool

    static let unavailable = InviteServerStatus(
        unlocked: false, code: nil, canEnterCode: false, enterCodeWindowEndsAt: nil,
        inviteRewardsUsed: 0, inviteRewardsMax: PoranekoInviteConfig.inviteRewardsMax,
        freeMonthsQueued: 0, freeUntil: nil, alreadyReferred: false
    )
}

enum InviteError: String {
    case invalid_code, own_code, code_full, window_closed, already_used, locked_not_paid
    case no_server, no_signed, claim_unavailable, one_pending_at_a_time, nothing_to_claim, network
}

@MainActor
final class InviteService: ObservableObject {
    @Published private(set) var server: InviteServerStatus?
    @Published private(set) var loading = false
    @Published var messageKey: String?
    @Published var enterCodeText = ""

    private let subscription: SubscriptionManager

    init(subscription: SubscriptionManager = .shared) {
        self.subscription = subscription
    }

    var paid: Bool { subscription.isPaidSubscriber }

    func refresh() async {
        messageKey = nil
        guard paid else {
            server = nil
            return
        }
        guard !PoranekoInviteConfig.baseURL.isEmpty else {
            server = nil // UI shows "coming soon"
            return
        }
        loading = true
        defer { loading = false }
        do {
            let json = try await post("/invite/status", extra: [:])
            server = parseStatus(json)
        } catch {
            server = .unavailable
        }
    }

    @discardableResult
    func enterCode() async -> Bool {
        messageKey = nil
        let code = enterCodeText.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard !code.isEmpty else { return false }
        do {
            let json = try await post("/invite/enter", extra: ["code": code])
            if json["ok"] as? Bool == true {
                enterCodeText = ""
                await refresh()
                messageKey = nil
                return true
            } else if let err = json["error"] as? String {
                messageKey = mapError(err)
            } else {
                messageKey = "inv_err_net"
            }
        } catch {
            messageKey = "inv_err_net"
        }
        return false
    }

    /// Claim next free month via Apple promotional offer signature from the server.
    /// With purchaseEnabled=false this never reaches StoreKit.
    func claim() async {
        messageKey = nil
        guard PoranekoInviteConfig.purchaseEnabled else {
            messageKey = "inv_claim_soon"
            return
        }
        guard !PoranekoInviteConfig.baseURL.isEmpty else {
            messageKey = "inv_soon"
            return
        }
        do {
            let json = try await post("/invite/claim", extra: [:])
            guard json["ok"] as? Bool == true,
                  let offer = json["offer"] as? [String: Any],
                  let offerID = offer["offerID"] as? String,
                  let keyID = offer["keyID"] as? String,
                  let nonceStr = offer["nonce"] as? String,
                  let nonce = UUID(uuidString: nonceStr),
                  let sigStr = offer["signature"] as? String,
                  let sig = Data(base64Encoded: sigStr),
                  let ts = offer["timestamp"] as? Int else {
                if let err = json["error"] as? String {
                    messageKey = mapError(err)
                } else {
                    messageKey = "inv_claim_soon"
                }
                return
            }
            try await subscription.purchaseOffer(
                offerID: offerID, keyID: keyID, nonce: nonce, signature: sig, timestamp: ts
            )
            await refresh()
        } catch {
            messageKey = "inv_err_net"
        }
    }

    // MARK: - network

    private func post(_ path: String, extra: [String: Any]) async throws -> [String: Any] {
        let base = PoranekoInviteConfig.baseURL.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        guard !base.isEmpty else { throw URLError(.badURL) }
        guard let signed = await subscription.signedTransaction(), !signed.isEmpty else {
            throw URLError(.userAuthenticationRequired)
        }
        var body: [String: Any] = ["signedTransaction": signed]
        for (k, v) in extra { body[k] = v }
        guard let url = URL(string: base + path) else { throw URLError(.badURL) }
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.httpBody = try JSONSerialization.data(withJSONObject: body)
        let (data, _) = try await URLSession.shared.data(for: req)
        let obj = try JSONSerialization.jsonObject(with: data) as? [String: Any] ?? [:]
        return obj
    }

    private func parseStatus(_ json: [String: Any]) -> InviteServerStatus {
        InviteServerStatus(
            unlocked: json["unlocked"] as? Bool ?? false,
            code: json["code"] as? String,
            canEnterCode: json["canEnterCode"] as? Bool ?? false,
            enterCodeWindowEndsAt: json["enterCodeWindowEndsAt"] as? TimeInterval,
            inviteRewardsUsed: json["inviteRewardsUsed"] as? Int ?? 0,
            inviteRewardsMax: json["inviteRewardsMax"] as? Int ?? PoranekoInviteConfig.inviteRewardsMax,
            freeMonthsQueued: json["freeMonthsQueued"] as? Int ?? 0,
            freeUntil: json["freeUntil"] as? TimeInterval,
            alreadyReferred: json["alreadyReferred"] as? Bool ?? false
        )
    }

    private func mapError(_ err: String) -> String {
        switch err {
        case "invalid_code": return "inv_err_invalid"
        case "own_code": return "inv_err_own"
        case "code_full": return "inv_err_full"
        case "window_closed": return "inv_err_window"
        case "already_used": return "inv_err_used"
        case "locked_not_paid": return "inv_err_locked"
        case "claim_unavailable": return "inv_claim_soon"
        case "one_pending_at_a_time": return "inv_err_pending"
        case "nothing_to_claim": return "inv_err_nothing"
        default: return "inv_err_net"
        }
    }
}
