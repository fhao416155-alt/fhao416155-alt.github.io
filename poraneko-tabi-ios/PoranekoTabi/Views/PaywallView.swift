import SwiftUI
import StoreKit
import UIKit

struct PaywallView: View {
    @EnvironmentObject private var subscription: SubscriptionManager
    @EnvironmentObject private var theme: ThemeManager
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    Text("🐱")
                        .font(.system(size: 56))
                        .accessibilityHidden(true)
                    Text(titleText)
                        .font(.system(size: 22, weight: .heavy, design: .rounded))
                        .foregroundStyle(theme.palette.textTitle)
                        .multilineTextAlignment(.center)
                    Text(subtitleText)
                        .font(.system(size: 14, weight: .medium, design: .rounded))
                        .foregroundStyle(theme.palette.textSecondary)
                        .multilineTextAlignment(.center)

                    VStack(alignment: .leading, spacing: 8) {
                        bullet(L10n.pwBullet1)
                        bullet(L10n.pwBullet2)
                        bullet(L10n.pwBullet3)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.top, 4)

                    priceBlock

                    if let msg = subscription.paywallMessage, !msg.isEmpty {
                        Text(msg)
                            .font(.system(size: 13, weight: .semibold, design: .rounded))
                            .foregroundStyle(theme.palette.textSecondary)
                            .multilineTextAlignment(.center)
                            .accessibilityIdentifier("pw.msg")
                    }

                    Button {
                        Task { await subscription.purchase() }
                    } label: {
                        Text(ctaText)
                            .font(.system(size: 16, weight: .heavy, design: .rounded))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .foregroundStyle(.white)
                            .background(
                                RoundedRectangle(cornerRadius: 16, style: .continuous)
                                    .fill(theme.palette.primaryButtonBottom)
                            )
                    }
                    .disabled(subscription.isBusy)
                    .accessibilityIdentifier("pw.buy")

                    Text(fineText)
                        .font(.system(size: 11, weight: .medium, design: .rounded))
                        .foregroundStyle(theme.palette.textSecondary)
                        .multilineTextAlignment(.center)
                        .accessibilityIdentifier("pw.fine")

                    HStack(spacing: 12) {
                        Link(L10n.pwTerms, destination: URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!)
                        Text("·").foregroundStyle(theme.palette.textSecondary)
                        Link(L10n.pwPrivacy, destination: URL(string: "https://fhao416155-alt.github.io/poranekotabi/privacy.html")!)
                    }
                    .font(.system(size: 12, weight: .semibold, design: .rounded))

                    Button(L10n.pwLater) {
                        subscription.showPaywall = false
                        dismiss()
                    }
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .foregroundStyle(theme.palette.textSecondary)
                    .accessibilityIdentifier("pw.later")
                }
                .padding(20)
                .background(
                    RoundedRectangle(cornerRadius: 28, style: .continuous)
                        .fill(Color.white.opacity(0.94))
                )
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
            }
            .background(AppCanvas().ignoresSafeArea())
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L10n.commonClose) {
                        subscription.showPaywall = false
                        dismiss()
                    }
                }
            }
            .accessibilityIdentifier("pw.main")
        }
        .task {
            if subscription.productDisplay == nil {
                await subscription.reloadProduct()
            }
        }
    }

    private func bullet(_ text: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Text("✓")
                .font(.system(size: 14, weight: .heavy))
                .foregroundStyle(theme.palette.accentGreen)
            Text(text)
                .font(.system(size: 14, weight: .medium, design: .rounded))
                .foregroundStyle(theme.palette.textPrimary)
        }
    }

    @ViewBuilder
    private var priceBlock: some View {
        if let p = subscription.productDisplay {
            VStack(spacing: 4) {
                Text(String(format: L10n.pwPriceMain, p.displayPrice))
                    .font(.system(size: 20, weight: .heavy, design: .rounded))
                    .foregroundStyle(theme.palette.textTitle)
                if p.introEligible {
                    Text(String(format: L10n.pwTrialNote, SubscriptionProduct.trialDays))
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                        .foregroundStyle(theme.palette.accentGreen)
                }
                Text(L10n.pwAutorenewNote)
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundStyle(theme.palette.textSecondary)
            }
            .padding(.vertical, 8)
            .accessibilityIdentifier("pw.price")
        } else {
            Button(L10n.pwPriceRetry) {
                Task { await subscription.reloadProduct() }
            }
            .font(.system(size: 13, weight: .semibold, design: .rounded))
            .accessibilityIdentifier("pw.price.retry")
        }
    }

    private var titleText: String {
        switch subscription.status.state {
        case .expired, .revoked: return L10n.pwTitleExpired
        case .retry: return L10n.pwTitleRetry
        case .trial, .active, .cancelled, .grace: return L10n.pwTitleSub
        case .none: return L10n.pwTitleNone
        }
    }

    private var subtitleText: String {
        let s = subscription.status
        switch s.state {
        case .expired, .revoked: return L10n.pwSubExpired
        case .retry: return L10n.pwSubRetry
        case .trial:
            return String(format: L10n.pwSubTrial, leftText(s.msLeft))
        case .active, .cancelled, .grace:
            return L10n.pwSubActive
        case .none: return L10n.pwSubNone
        }
    }

    private var ctaText: String {
        if subscription.isBusy { return L10n.pwBusy }
        if let p = subscription.productDisplay, p.introEligible {
            return String(format: L10n.pwCtaTrial, SubscriptionProduct.trialDays)
        }
        if let p = subscription.productDisplay {
            return String(format: L10n.pwCtaSub, p.displayPrice)
        }
        return L10n.pwCtaSubFallback
    }

    private var fineText: String {
        let price = subscription.productDisplay?.displayPrice ?? "¥200"
        if subscription.productDisplay?.introEligible == true {
            return String(format: L10n.pwFineTrial, SubscriptionProduct.trialDays, price)
        }
        return String(format: L10n.pwFineSub, price)
    }

    private func leftText(_ ms: TimeInterval) -> String {
        let total = Int(ms / 1000)
        let d = total / 86400
        let h = (total % 86400) / 3600
        if d > 0 { return String(format: L10n.pwLeftDays, d) }
        if h > 0 { return String(format: L10n.pwLeftHours, h) }
        return L10n.pwLeftSoon
    }
}

/// Subscription + invite block embedded in Notices (settings) sheet.
struct SubscriptionSettingsSection: View {
    var languageCode: AppLanguageCode = AppLanguage.current
    @ObservedObject private var language = AppLanguage.shared
    @EnvironmentObject private var subscription: SubscriptionManager
    @EnvironmentObject private var theme: ThemeManager
    @StateObject private var invite = InviteService()

    var body: some View {
        let _ = language.effective
        Section {
            Button {
                subscription.paywallMessage = nil
                subscription.showPaywall = true
            } label: {
                VStack(alignment: .leading, spacing: 4) {
                    Text(badgeTitle)
                        .foregroundStyle(theme.palette.textPrimary)
                        .font(.system(size: 15, weight: .semibold, design: .rounded))
                    Text(badgeSub)
                        .font(.caption)
                        .foregroundStyle(theme.palette.textSecondary)
                }
            }
            .accessibilityIdentifier("settings.subscription")

            Button(L10n.pwManage) {
                Task { await subscription.manage() }
            }
            .foregroundStyle(theme.palette.textPrimary)
            .accessibilityIdentifier("settings.manage")

            Button(L10n.pwRestore) {
                Task { await subscription.restore() }
            }
            .foregroundStyle(theme.palette.textPrimary)
            .accessibilityIdentifier("settings.restore")

            if let msg = subscription.paywallMessage, !msg.isEmpty, !subscription.showPaywall {
                Text(msg)
                    .font(.footnote)
                    .foregroundStyle(theme.palette.textSecondary)
            }
        } header: {
            SettingsPageHeaderLabel(title: L10n.pwSubSection)
        }
        .listRowBackground(theme.palette.cardBg)

        Section {
            inviteBlock
        }
        .listRowBackground(theme.palette.cardBg)
        .task { await invite.refresh() }
        .onChange(of: subscription.status) { _ in
            Task { await invite.refresh() }
        }
    }

    private var badgeTitle: String {
        switch subscription.status.state {
        case .none: return L10n.subBadgeNone
        case .expired, .revoked: return L10n.subBadgeExpired
        case .retry: return L10n.subBadgeRetry
        case .trial: return L10n.subBadgeTrial
        case .active, .cancelled, .grace: return L10n.subBadgeActive
        }
    }

    private var badgeSub: String {
        if subscription.status.isTrial {
            return String(format: L10n.pwSubTrial, leftShort(subscription.status.msLeft))
        }
        if subscription.status.locked {
            return L10n.pwSubExpired
        }
        return L10n.pwSubActive
    }

    private func leftShort(_ ms: TimeInterval) -> String {
        let total = Int(ms / 1000)
        let d = total / 86400
        let h = (total % 86400) / 3600
        if d > 0 { return String(format: L10n.pwLeftDays, d) }
        if h > 0 { return String(format: L10n.pwLeftHours, h) }
        return L10n.pwLeftSoon
    }

    @ViewBuilder
    private var inviteBlock: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label(L10n.invTitle, systemImage: "gift.fill")
                .font(.system(size: 15, weight: .bold, design: .rounded))
                .foregroundStyle(theme.palette.textPrimary)

            if !invite.paid {
                Text(L10n.invLocked)
                    .font(.footnote)
                    .foregroundStyle(theme.palette.textSecondary)
                    .accessibilityIdentifier("invite.locked")
            } else if invite.loading {
                Text(L10n.invLoading)
                    .font(.footnote)
                    .foregroundStyle(theme.palette.textSecondary)
            } else if PoranekoInviteConfig.baseURL.isEmpty {
                Text(L10n.invSoon)
                    .font(.footnote)
                    .foregroundStyle(theme.palette.textSecondary)
                    .accessibilityIdentifier("invite.soon")
            } else if let s = invite.server, s.unlocked {
                if let code = s.code {
                    HStack {
                        Text(L10n.invMyCode)
                            .font(.caption)
                            .foregroundStyle(theme.palette.textSecondary)
                        Spacer()
                        Text(code)
                            .font(.system(size: 18, weight: .heavy, design: .monospaced))
                            .accessibilityIdentifier("invite.code")
                        Button(L10n.invCopy) {
                            UIPasteboard.general.string = code
                        }
                        .font(.caption.weight(.bold))
                    }
                }
                Text(String(format: L10n.invCount, s.inviteRewardsUsed, s.inviteRewardsMax))
                    .font(.caption)
                    .foregroundStyle(theme.palette.textSecondary)
                if s.canEnterCode {
                    HStack {
                        TextField(L10n.invEnterPh, text: $invite.enterCodeText)
                            .textInputAutocapitalization(.characters)
                            .autocorrectionDisabled()
                            .accessibilityIdentifier("invite.input")
                        Button(L10n.invEnterBtn) {
                            Task { await invite.enterCode() }
                        }
                        .accessibilityIdentifier("invite.enter")
                    }
                }
                if s.freeMonthsQueued > 0 {
                    Button(PoranekoInviteConfig.purchaseEnabled
                           ? String(format: L10n.invClaim, s.freeMonthsQueued)
                           : String(format: L10n.invClaimSoon, s.freeMonthsQueued)) {
                        Task { await invite.claim() }
                    }
                    .disabled(!PoranekoInviteConfig.purchaseEnabled)
                    .accessibilityIdentifier("invite.claim")
                }
            } else {
                Text(L10n.invOffline)
                    .font(.footnote)
                    .foregroundStyle(theme.palette.textSecondary)
            }

            if let key = invite.messageKey {
                Text(inviteMessage(key))
                    .font(.footnote)
                    .foregroundStyle(theme.palette.textSecondary)
            }
        }
        .accessibilityIdentifier("invite.box")
    }

    private func inviteMessage(_ key: String) -> String {
        switch key {
        case "inv_err_invalid": return L10n.invErrInvalid
        case "inv_err_own": return L10n.invErrOwn
        case "inv_err_full": return L10n.invErrFull
        case "inv_err_window": return L10n.invErrWindow
        case "inv_err_used": return L10n.invErrUsed
        case "inv_err_locked": return L10n.invErrLocked
        case "inv_claim_soon": return String(format: L10n.invClaimSoon, 1)
        case "inv_soon": return L10n.invSoon
        case "inv_err_pending": return L10n.invErrPending
        case "inv_err_nothing": return L10n.invErrNothing
        default: return L10n.invErrNet
        }
    }
}
