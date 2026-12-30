import XCTest
@testable import PoranekoTabi

final class SubscriptionAccessTests: XCTestCase {
    private var mem: [String: String] = [:]
    private var clock: Date = Date(timeIntervalSince1970: 1_700_000_000)

    private func make() -> SubscriptionAccess {
        mem = [:]
        return SubscriptionAccess(
            now: { self.clock },
            localGet: { self.mem[$0] },
            localSet: { self.mem[$0] = $1 },
            localRemove: { self.mem.removeValue(forKey: $0) }
        ).initSync()
    }

    func testNoneIsLocked() {
        let a = make()
        let s = a.status()
        XCTAssertEqual(s.state, .none)
        XCTAssertTrue(s.locked)
        XCTAssertFalse(a.canCreateContent)
    }

    func testTrialUnlocks() {
        let a = make()
        a.apply(StoreEntitlementInfo(
            entitled: true, state: "subscribed",
            expiresAt: clock.timeIntervalSince1970 + 3 * 86400,
            graceUntil: 0, isTrial: true, willRenew: true, signedTransaction: nil
        ))
        let s = a.status()
        XCTAssertEqual(s.state, .trial)
        XCTAssertFalse(s.locked)
        XCTAssertTrue(a.canCreateContent)
    }

    func testExpiredLocks() {
        let a = make()
        a.apply(StoreEntitlementInfo(
            entitled: true, state: "subscribed",
            expiresAt: clock.timeIntervalSince1970 + 10,
            graceUntil: 0, isTrial: false, willRenew: true, signedTransaction: nil
        ))
        XCTAssertFalse(a.status().locked)
        clock = clock.addingTimeInterval(20)
        XCTAssertTrue(a.status().locked)
        XCTAssertEqual(a.status().state, .expired)
    }

    func testCancelledStillOpenUntilExpiry() {
        let a = make()
        a.apply(StoreEntitlementInfo(
            entitled: true, state: "subscribed",
            expiresAt: clock.timeIntervalSince1970 + 86400,
            graceUntil: 0, isTrial: false, willRenew: false, signedTransaction: nil
        ))
        let s = a.status()
        XCTAssertEqual(s.state, .cancelled)
        XCTAssertFalse(s.locked)
    }

    func testRetryLocks() {
        let a = make()
        a.apply(StoreEntitlementInfo(
            entitled: false, state: "retry",
            expiresAt: clock.timeIntervalSince1970 + 86400,
            graceUntil: 0, isTrial: false, willRenew: true, signedTransaction: nil
        ))
        XCTAssertTrue(a.status().locked)
        XCTAssertEqual(a.status().state, .retry)
    }

    func testGraceUnlocks() {
        let a = make()
        a.apply(StoreEntitlementInfo(
            entitled: true, state: "grace",
            expiresAt: clock.timeIntervalSince1970 + 100,
            graceUntil: clock.timeIntervalSince1970 + 86400,
            isTrial: false, willRenew: true, signedTransaction: nil
        ))
        XCTAssertEqual(a.status().state, .grace)
        XCTAssertFalse(a.status().locked)
    }

    func testDebugExpireForcesLock() {
        let a = make()
        a.apply(StoreEntitlementInfo(
            entitled: true, state: "subscribed",
            expiresAt: clock.timeIntervalSince1970 + 86400,
            graceUntil: 0, isTrial: true, willRenew: true, signedTransaction: nil
        ))
        XCTAssertFalse(a.status().locked)
        a.setDebugExpire(true)
        XCTAssertTrue(a.status().locked)
        a.setDebugExpire(false)
        XCTAssertFalse(a.status().locked)
    }

    func testClockRollbackUsesMaxSeen() {
        let a = make()
        a.apply(StoreEntitlementInfo(
            entitled: true, state: "subscribed",
            expiresAt: clock.timeIntervalSince1970 + 5,
            graceUntil: 0, isTrial: false, willRenew: true, signedTransaction: nil
        ))
        clock = clock.addingTimeInterval(10) // expire
        XCTAssertTrue(a.status().locked)
        clock = clock.addingTimeInterval(-1000) // roll back
        XCTAssertTrue(a.status().locked) // still locked via maxSeen
    }

    func testProductIDIsPoranekoNotVoiceledger() {
        XCTAssertEqual(SubscriptionProduct.monthlyID, "com.fhao.poranekotabi.premium.monthly")
        XCTAssertFalse(SubscriptionProduct.monthlyID.contains("voiceledger"))
        XCTAssertEqual(SubscriptionProduct.trialDays, 3)
        XCTAssertFalse(PoranekoInviteConfig.purchaseEnabled)
        XCTAssertEqual(PoranekoInviteConfig.baseURL, "https://poraneko-invite.fhao416155.workers.dev")
    }
}
