import SwiftUI
import UIKit

struct InviteView: View {
    @EnvironmentObject private var theme: ThemeManager
    @EnvironmentObject private var subscription: SubscriptionManager
    @ObservedObject private var language = AppLanguage.shared
    @Environment(\.dismiss) private var dismiss
    @StateObject private var invite = InviteService()
    @State private var feedback: String?
    @State private var submitting = false
    @State private var showSubscription = false
    @FocusState private var inputFocused: Bool

    private func t(_ zh: String, _ en: String, _ ja: String) -> String {
        AppLanguage.pick(zh: zh, en: en, ja: ja)
    }

#if DEBUG
    /// Screenshot tests only: a local sample code, never sent to the invite server.
    private var debugShareFixture: Bool {
        ProcessInfo.processInfo.arguments.contains("-UITEST_INVITE_SHARE")
    }
#else
    private var debugShareFixture: Bool { false }
#endif

    private var activeStatus: InviteServerStatus? {
#if DEBUG
        if debugShareFixture {
            return InviteServerStatus(
                unlocked: true, code: "DEMO1234", canEnterCode: false,
                enterCodeWindowEndsAt: nil, inviteRewardsUsed: 0,
                inviteRewardsMax: PoranekoInviteConfig.inviteRewardsMax,
                freeMonthsQueued: 0, freeUntil: nil, alreadyReferred: false
            )
        }
#endif
        guard subscription.isPaidSubscriber, !invite.loading,
              let status = invite.server, status.unlocked else { return nil }
        return status
    }

    private var myCode: String? {
        guard let code = activeStatus?.code, !code.isEmpty else { return nil }
        return code
    }

    private var trimmedInput: String {
        invite.enterCodeText.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private let headerBrown = Color(red: 0.36, green: 0.23, blue: 0.15)
    private let headerCream = Color(red: 0.98, green: 0.96, blue: 0.92)

    var body: some View {
        let _ = language.effective
        ZStack {
            AppCanvas().ignoresSafeArea()
            VStack(spacing: 0) {
                HStack(spacing: 10) {
                    Button {
                        dismiss()
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "chevron.left")
                            Text(L10n.tabSettings)
                        }
                        .font(.system(size: 15, weight: .semibold, design: .rounded))
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("invite.back")

                    Spacer(minLength: 4)
                    Text(t("邀请朋友", "Invite friends", "友だちを招待"))
                        .font(.system(size: 22, weight: .heavy, design: .rounded))
                        .lineLimit(1)
                        .accessibilityAddTraits(.isHeader)
                        .accessibilityIdentifier("invite.title")
                    Spacer(minLength: 4)
                    // Balance the back button so the title stays centered.
                    HStack(spacing: 4) {
                        Image(systemName: "chevron.left")
                        Text(L10n.tabSettings)
                    }
                    .font(.system(size: 15, weight: .semibold, design: .rounded))
                    .hidden()
                    .accessibilityHidden(true)
                }
                .foregroundStyle(headerBrown)
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .frame(maxWidth: .infinity)
                .background(headerCream.ignoresSafeArea(edges: .top))
                .zIndex(1)

                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        if !subscription.isPaidSubscriber && !debugShareFixture {
                            card {
                                Label {
                                    Text(t("需要先正式订阅才能使用邀请功能", "A paid subscription is required to use invitations", "招待機能を使うには有料登録が必要です"))
                                        .font(.system(size: 15, weight: .bold, design: .rounded))
                                        .fixedSize(horizontal: false, vertical: true)
                                } icon: {
                                    Image(systemName: "lock.fill")
                                }
                                .foregroundStyle(theme.palette.textPrimary)

                                detail(L10n.invLocked)
                                    .accessibilityIdentifier("invite.locked")

                                Button {
                                    inputFocused = false
                                    showSubscription = true
                                } label: {
                                    Text(t("查看订阅", "View subscription", "サブスクを見る"))
                                        .font(.system(size: 14, weight: .bold, design: .rounded))
                                        .foregroundStyle(theme.palette.textPrimary)
                                        .frame(maxWidth: .infinity, minHeight: 38)
                                }
                                .buttonStyle(.plain)
                                .background(fieldBackground)
                                .accessibilityIdentifier("invite.subscribe")
                            }
                        }

                        myCodeCard
                        enterCodeCard
                        rulesCard
                    }
                    .padding(16)
                    .padding(.bottom, 12)
                }
                .scrollDismissesKeyboard(.interactively)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("screen.invite")
        .tint(theme.palette.textPrimary)
        .task { await invite.refresh() }
        .onChange(of: subscription.status) { _ in
            Task { await invite.refresh() }
        }
        .sheet(isPresented: $showSubscription, onDismiss: {
            Task { await invite.refresh() }
        }) {
            PaywallView()
                .environmentObject(subscription)
                .environmentObject(theme)
                .environmentObject(language)
        }
    }

    private var myCodeCard: some View {
        card {
            heading(L10n.invMyCode, icon: "gift.fill")

            HStack {
                Text(myCode ?? "— — — —")
                    .font(.system(size: 26, weight: .heavy, design: .monospaced))
                    .tracking(2)
                    .foregroundStyle(theme.palette.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .accessibilityIdentifier("invite.code")
            }
            .frame(maxWidth: .infinity, minHeight: 46)
            .background(fieldBackground)

            HStack(spacing: 10) {
                Button {
                    if let code = myCode {
                        UIPasteboard.general.string = code
                        feedback = t("已复制邀请码", "Invite code copied", "招待コードをコピーしました")
                    }
                } label: {
                    secondaryLabel(L10n.invCopy, icon: "doc.on.doc")
                }
                .buttonStyle(.plain)
                .disabled(myCode == nil)
                .opacity(myCode == nil ? 0.55 : 1)
                .accessibilityIdentifier("invite.copy")

                if let code = myCode {
                    Button {
                        shareInviteCard(code)
                    } label: {
                        secondaryLabel(t("分享", "Share", "シェア"), icon: "square.and.arrow.up")
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("invite.share")
                } else {
                    Button {
                    } label: {
                        secondaryLabel(t("分享", "Share", "シェア"), icon: "square.and.arrow.up")
                    }
                    .buttonStyle(.plain)
                    .disabled(true)
                    .opacity(0.55)
                    .accessibilityIdentifier("invite.share")
                }
            }

            if let s = activeStatus {
                detail(String(format: L10n.invCount, s.inviteRewardsUsed, s.inviteRewardsMax))
                if let until = s.freeUntil {
                    detail(t("免费期限至 \(formatDate(until))", "Free until \(formatDate(until))", "無料期間の終了日：\(formatDate(until))"))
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
            } else if subscription.isPaidSubscriber {
                if invite.loading {
                    detail(L10n.invLoading)
                } else {
                    detail(PoranekoInviteConfig.baseURL.isEmpty ? L10n.invSoon : L10n.invOffline)
                    Button(t("重新加载", "Try again", "再読み込み")) {
                        Task { await invite.refresh() }
                    }
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .foregroundStyle(theme.palette.textPrimary)
                    .accessibilityIdentifier("invite.retry")
                }
            }

            if let copied = feedback {
                detail(copied)
                    .accessibilityIdentifier("invite.copy.message")
            }
        }
    }


    private var enterCodeCard: some View {
        card {
            heading(t("填写朋友的邀请码", "Enter a friend’s invite code", "友だちの招待コードを入力"), icon: "ticket.fill")

            HStack(spacing: 10) {
                TextField("", text: $invite.enterCodeText, prompt:
                    Text(t("请输入邀请码", "Enter invite code", "招待コードを入力"))
                        .foregroundColor(theme.palette.textPrimary.opacity(0.7))
                )
                    .font(.system(size: 16, weight: .semibold, design: .rounded))
                    .foregroundStyle(theme.palette.textPrimary)
                    .textInputAutocapitalization(.characters)
                    .autocorrectionDisabled()
                    .submitLabel(.done)
                    .focused($inputFocused)
                    .onSubmit { submitCode() }
                    .padding(.horizontal, 12)
                    .frame(minHeight: 48)
                    .background(fieldBackground)
                    .accessibilityIdentifier("invite.input")

                Button {
                    submitCode()
                } label: {
                    Text(t("确定", "Confirm", "決定"))
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 18)
                        .frame(minWidth: 76, minHeight: 48)
                        .background(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(theme.palette.primaryButtonBottom)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .stroke(theme.palette.textPrimary.opacity(0.8), lineWidth: 1.5)
                        )
                }
                .buttonStyle(.plain)
                .disabled(submitting || invite.loading)
                .accessibilityIdentifier("invite.enter")
            }

            if !subscription.isPaidSubscriber {
                detail(t("正式付费订阅后，可在首次付费后的 48 小时内填写。",
                         "After your first paid subscription charge, you can enter a code within 48 hours.",
                         "有料登録後、初回のお支払いから48時間以内に入力できます。"))
            } else if let s = activeStatus {
                if s.canEnterCode {
                    if let end = s.enterCodeWindowEndsAt {
                        detail(t("请在 \(formatDate(end, time: true)) 前填写（只能填一次）。",
                                 "Enter a code before \(formatDate(end, time: true)) (once only).",
                                 "\(formatDate(end, time: true)) までに入力してください（1回のみ）。"))
                    }
                } else if s.alreadyReferred {
                    detail(L10n.invErrUsed)
                } else {
                    detail(L10n.invErrWindow)
                }
            }

            if let message = localMessage {
                detail(message)
                    .accessibilityIdentifier("invite.message")
            } else if let key = invite.messageKey {
                detail(inviteMessage(key))
                    .accessibilityIdentifier("invite.message")
            } else if submittedSuccessfully {
                detail(t("填写成功！双方各得 1 个月免费。",
                         "Code accepted! You both get 1 free month.",
                         "入力できました！2人とも1か月無料です。"))
                    .accessibilityIdentifier("invite.message")
            }
        }
    }

    @State private var localMessage: String?
    @State private var submittedSuccessfully = false

    private var rules: [String] {
        [
            t("把你的邀请码分享给朋友。朋友正式订阅并填写你的邀请码后，双方各得 1 个月免费。",
              "Share your invite code with a friend. When your friend pays for a subscription and enters your code, you both get 1 free month.",
              "自分の招待コードを友だちにシェアしてください。友だちが有料登録をして招待コードを入力すると、2人とも1か月無料になります。"),
            t("需要先正式付费订阅才能使用。免费试用期间不能使用。",
              "A paid subscription is required. Invitations cannot be used during the free trial.",
              "利用するには有料登録が必要です。無料トライアル中は使えません。"),
            t("朋友的邀请码只能在首次付费后 48 小时内填写，每人只能成功填写一次。不能填写自己的邀请码。",
              "A friend’s code must be entered within 48 hours of your first payment, and each person can successfully enter a code only once. You cannot enter your own code.",
              "友だちの招待コードは、初回のお支払いから48時間以内に入力できます。入力できるのは1人1回のみで、自分の招待コードは入力できません。"),
            t("通过邀请朋友最多可获得 \(PoranekoInviteConfig.inviteRewardsMax) 个月免费，另可因填写朋友的邀请码获得 1 个月免费。",
              "You can earn up to \(PoranekoInviteConfig.inviteRewardsMax) free months by inviting friends, plus 1 free month by entering a friend’s code.",
              "友だちの招待で最大\(PoranekoInviteConfig.inviteRewardsMax)か月、友だちの招待コードを入力してさらに1か月無料になります。")
        ]
    }

    private var rulesCard: some View {
        card {
            heading(t("邀请规则", "Invitation rules", "招待のルール"), icon: "info.circle.fill")
            ForEach(Array(rules.enumerated()), id: \.offset) { item in
                HStack(alignment: .top, spacing: 7) {
                    Text("•")
                    Text(item.element)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .font(.system(size: 13, weight: .medium, design: .rounded))
                .foregroundStyle(theme.palette.textPrimary)
            }
            if !PoranekoInviteConfig.purchaseEnabled {
                detail(t("免费月领取功能即将开放。", "Claiming free months will be available soon.", "無料月の受け取りは近日公開します。"))
            }
        }
    }

    private func submitCode() {
        guard !submitting else { return }
        inputFocused = false
        localMessage = nil
        submittedSuccessfully = false
        invite.messageKey = nil

        guard subscription.isPaidSubscriber else {
            localMessage = L10n.invErrLocked
            return
        }
        guard !invite.loading else { return }
        guard let s = activeStatus else {
            localMessage = L10n.invOffline
            return
        }
        guard s.canEnterCode else {
            localMessage = s.alreadyReferred ? L10n.invErrUsed : L10n.invErrWindow
            return
        }
        guard !trimmedInput.isEmpty else {
            localMessage = t("请输入朋友的邀请码。", "Please enter a friend’s invite code.", "友だちの招待コードを入力してください。")
            return
        }
        submitting = true
        Task {
            let ok = await invite.enterCode()
            submittedSuccessfully = ok
            submitting = false
        }
    }

    private func shareInviteCard(_ code: String) {
        inputFocused = false
        let message = shareText(code)
        let card = InviteShareCard(
            code: code,
            message: message,
            palette: theme.palette,
            appName: InviteShareCard.localizedAppName(for: AppLanguage.current),
            title: t("邀请朋友", "Invite friends", "友だちを招待"),
            codeLabel: L10n.invMyCode,
            language: AppLanguage.current
        )
        guard let image = card.renderImage() else {
            feedback = t("邀请图片生成失败，请重试", "Could not create the invite image. Please try again.", "招待画像を作成できませんでした。もう一度お試しください。")
            return
        }
        let toast = t("已复制邀请文案", "Invite message copied", "招待文をコピーしました")
        feedback = nil
        let presented = InviteImageSharer.present(image: image, clipboardText: message, toast: toast)
#if DEBUG
        if debugShareFixture {
            let dir = FileManager.default.temporaryDirectory
            let lang = language.effective.rawValue
            try? image.pngData()?.write(to: dir.appendingPathComponent("invite_card_\(lang).png"))
            let copied = UIPasteboard.general.string == message
            let info = "language=\(lang) presented=\(presented) clipboardMatches=\(copied) size=\(image.size) skin=\(theme.palette.id)\n\(message)\n"
            try? info.write(to: dir.appendingPathComponent("invite_share_\(lang).txt"), atomically: true, encoding: .utf8)
        }
#endif
        if !presented {
            feedback = t("无法打开分享，请重试", "Could not open sharing. Please try again.", "共有画面を開けませんでした。もう一度お試しください。")
        }
    }

    private func shareText(_ code: String) -> String {
        t("用我的邀请码 \(code) 加入喵拍旅账，正式付费后我们都能获得 1 个月免费！",
          "Use my invite code \(code) to join Poraneko Tabi. After a paid subscription, we both get 1 free month!",
          "招待コード \(code) でぽらねこ旅に参加してね。有料登録後、2人とも1か月無料になります！")
    }

    private func formatDate(_ ms: TimeInterval, time: Bool = false) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: language.effective.rawValue)
        f.timeZone = TimeZone(identifier: "Asia/Tokyo")
        f.dateFormat = time ? "yyyy-MM-dd HH:mm" : "yyyy-MM-dd"
        return f.string(from: Date(timeIntervalSince1970: ms / 1000))
    }

    private var fieldBackground: some View {
        RoundedRectangle(cornerRadius: 12, style: .continuous)
            .fill(theme.palette.cardBgSecondary)
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(theme.palette.textPrimary.opacity(0.6), lineWidth: 1.2)
            )
    }

    private func card<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            content()
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            if theme.palette.isDark {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(theme.palette.cardBg)
            } else {
                CuteCardDecoration(kind: CuteDecorKind.current(theme), radius: 18)
            }
        }
    }

    private func heading(_ title: String, icon: String) -> some View {
        Label(title, systemImage: icon)
            .font(.system(size: 16, weight: .bold, design: .rounded))
            .foregroundStyle(theme.palette.textPrimary)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
    }

    private func detail(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 13, weight: .medium, design: .rounded))
            .foregroundStyle(theme.palette.textPrimary)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func secondaryLabel(_ title: String, icon: String) -> some View {
        Label(title, systemImage: icon)
            .font(.system(size: 15, weight: .bold, design: .rounded))
            .foregroundStyle(theme.palette.textPrimary)
            .frame(maxWidth: .infinity, minHeight: 44)
            .background(fieldBackground)
            .contentShape(Rectangle())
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
