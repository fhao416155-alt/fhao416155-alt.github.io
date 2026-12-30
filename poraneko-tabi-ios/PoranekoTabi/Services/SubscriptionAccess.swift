import Foundation

/// Subscription access state machine — same rules as 喵喵爱记账 `access.js`.
/// Product: auto-renew monthly `com.fhao.poranekotabi.premium.monthly`
/// (new users get a 3-day free trial via StoreKit introductory offer).
/// Unlock = trial / active / cancelled (still entitled) / grace.
/// When locked: existing journal / tickets / stamps stay readable; creating new content needs trial or subscription.
enum SubscriptionProduct {
    static let monthlyID = "com.fhao.poranekotabi.premium.monthly"
    static let trialDays = 3
}

enum AccessState: String, Codable, Equatable {
    case none
    case trial
    case active
    case cancelled
    case grace
    case retry
    case expired
    case revoked
}

struct AccessSubCache: Codable, Equatable {
    var exp: TimeInterval
    var grace: TimeInterval
    var trial: Bool
    var renew: Bool
    var state: String
    var entitled: Bool?

    var until: TimeInterval { max(exp, grace) }
}

struct AccessSnapshot: Codable, Equatable {
    var sub: AccessSubCache?
    var m: TimeInterval // maxSeen — anti clock rollback
}

struct AccessStatus: Equatable {
    var state: AccessState
    var locked: Bool
    var expiresAt: Date?
    var isTrial: Bool
    var willRenew: Bool
    var msLeft: TimeInterval
}

/// StoreKit entitlement payload applied into the local cache.
struct StoreEntitlementInfo: Equatable {
    var entitled: Bool
    var state: String // none | subscribed | grace | retry | expired | revoked
    var expiresAt: TimeInterval
    var graceUntil: TimeInterval
    var isTrial: Bool
    var willRenew: Bool
    var signedTransaction: String?
}

/// Pure logic (unit-testable). Persistence is injected.
final class SubscriptionAccess {
    static let accessKey = "poraneko.access.v1"
    static let debugKey = "poraneko.debugExpire.v1"

    private let now: () -> Date
    private let localGet: (String) -> String?
    private let localSet: (String, String) -> Void
    private let localRemove: (String) -> Void

    private var sub: AccessSubCache?
    private var maxSeen: TimeInterval = 0
    private(set) var ready = false
    private var lastPersist: TimeInterval = 0

    private static let open: Set<AccessState> = [.trial, .active, .cancelled, .grace]

    init(
        now: @escaping () -> Date = Date.init,
        localGet: @escaping (String) -> String? = { UserDefaults.standard.string(forKey: $0) },
        localSet: @escaping (String, String) -> Void = { UserDefaults.standard.set($1, forKey: $0) },
        localRemove: @escaping (String) -> Void = { UserDefaults.standard.removeObject(forKey: $0) }
    ) {
        self.now = now
        self.localGet = localGet
        self.localSet = localSet
        self.localRemove = localRemove
    }

    @discardableResult
    func initSync() -> SubscriptionAccess {
        merge(parse(localGet(Self.accessKey)))
        let t = now().timeIntervalSince1970
        if t > maxSeen { maxSeen = t }
        persist(force: true)
        ready = true
        return self
    }

    func apply(_ info: StoreEntitlementInfo?) {
        guard let info else { return }
        let s = info.state
        if !s.isEmpty, s != "none" {
            sub = AccessSubCache(
                exp: info.expiresAt,
                grace: info.graceUntil,
                trial: info.isTrial,
                renew: info.willRenew,
                state: s,
                entitled: (s == "revoked" || s == "expired" || s == "retry") ? false : info.entitled
            )
        } else if info.entitled {
            // StoreKit said entitled but state none — treat as subscribed cache
            sub = AccessSubCache(
                exp: info.expiresAt,
                grace: 0,
                trial: info.isTrial,
                renew: info.willRenew,
                state: "subscribed",
                entitled: true
            )
        }
        // state "none" with entitled false: keep cache (reinstall / offline)
        persist(force: true)
    }

    func status() -> AccessStatus {
        let t = now().timeIntervalSince1970
        if t > maxSeen {
            maxSeen = t
            persist(force: false)
        }
        let clock = max(t, maxSeen)

        if localGet(Self.debugKey) == "1" {
            return AccessStatus(state: .expired, locked: true, expiresAt: nil, isTrial: false, willRenew: false, msLeft: 0)
        }

        guard let sub else {
            return AccessStatus(state: .none, locked: true, expiresAt: nil, isTrial: false, willRenew: false, msLeft: 0)
        }

        let until = sub.until
        let raw = sub.state.lowercased()
        var state: AccessState
        switch raw {
        case "grace": state = .grace
        case "retry": state = .retry
        case "revoked": state = .revoked
        case "expired": state = .expired
        case "subscribed", "active":
            if sub.trial { state = .trial }
            else if sub.renew == false { state = .cancelled }
            else { state = .active }
        default:
            if sub.trial { state = .trial }
            else if sub.renew == false { state = .cancelled }
            else { state = .active }
        }

        if raw == "retry" {
            return AccessStatus(state: .retry, locked: true, expiresAt: Date(timeIntervalSince1970: until), isTrial: sub.trial, willRenew: sub.renew, msLeft: 0)
        }
        if raw == "revoked" || raw == "expired" || (until > 0 && clock >= until) || sub.entitled == false {
            return AccessStatus(state: .expired, locked: true, expiresAt: until > 0 ? Date(timeIntervalSince1970: until) : nil, isTrial: false, willRenew: false, msLeft: 0)
        }

        let left = max(0, until - clock)
        let open = Self.open.contains(state)
        return AccessStatus(
            state: state,
            locked: !open,
            expiresAt: until > 0 ? Date(timeIntervalSince1970: until) : nil,
            isTrial: sub.trial || state == .trial,
            willRenew: sub.renew,
            msLeft: left * 1000
        )
    }

    var canCreateContent: Bool { !status().locked }

    func setDebugExpire(_ on: Bool) {
        if on { localSet(Self.debugKey, "1") } else { localRemove(Self.debugKey) }
    }

    // MARK: - private

    private func parse(_ s: String?) -> AccessSnapshot? {
        guard let s, let data = s.data(using: .utf8) else { return nil }
        return try? JSONDecoder().decode(AccessSnapshot.self, from: data)
    }

    private func merge(_ snap: AccessSnapshot?) {
        guard let snap else { return }
        if snap.m > maxSeen { maxSeen = snap.m }
        if let a = snap.sub {
            if sub == nil || a.until > (sub?.until ?? 0) { sub = a }
        }
    }

    private func persist(force: Bool) {
        let t = now().timeIntervalSince1970
        if !force, t - lastPersist < 60 { return }
        lastPersist = t
        let snap = AccessSnapshot(sub: sub, m: maxSeen)
        if let data = try? JSONEncoder().encode(snap), let s = String(data: data, encoding: .utf8) {
            localSet(Self.accessKey, s)
        }
    }
}

#if DEBUG
extension SubscriptionAccess {
    /// Saves the in-memory subscription state so tests can restore it exactly.
    func makeStateRestorerForTesting() -> () -> Void {
        let savedSub = sub
        let savedMaxSeen = maxSeen
        let savedReady = ready
        let savedLastPersist = lastPersist
        return { [self] in
            sub = savedSub
            maxSeen = savedMaxSeen
            ready = savedReady
            lastPersist = savedLastPersist
        }
    }
}
#endif
