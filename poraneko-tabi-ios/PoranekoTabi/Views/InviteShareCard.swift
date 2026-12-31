import SwiftUI
import UIKit

struct InviteShareCard: View {
    let code: String
    let message: String
    let palette: ThemePalette
    let appName: String
    let title: String
    let codeLabel: String

    private var mascot: UIImage? {
        let name = palette.mascotAsset ?? MascotCatalog.baseAsset
        guard let image = UIImage(named: name) ?? UIImage(named: MascotCatalog.baseAsset) else { return nil }
        return Self.trimTransparentEdges(image)
    }

    var language: AppLanguageCode? = nil

    // App Store Connect currently has only the Japanese primary store localization.
    // Chinese and English App Store pages fall back to that primary name.
    static let appStoreName = "ぽらねこ旅"
    static let appIconAsset = "invite_app_icon"

    private var cardLanguage: AppLanguageCode {
        if let language { return language }
        switch appName {
        case "喵拍旅账": return .zhHans
        case "Poraneko Tabi": return .en
        case "ぽらねこ旅": return .ja
        default: return AppLanguage.current
        }
    }

    static func localizedAppName(for language: AppLanguageCode) -> String {
        switch language {
        case .zhHans: return "喵拍旅账"
        case .en: return "Poraneko Tabi"
        case .ja: return appStoreName
        }
    }

    private var headerName: String {
        Self.localizedAppName(for: cardLanguage)
    }

    static func searchText(for language: AppLanguageCode) -> String {
        switch language {
        case .zhHans: return "在 App Store 搜索「\(appStoreName)」"
        case .en: return "Search App Store for “\(appStoreName)”"
        case .ja: return "App Store で「\(appStoreName)」を検索"
        }
    }

    var body: some View {
        VStack(spacing: 14) {
            VStack(spacing: 12) {
                HStack(spacing: 12) {
                    if let icon = UIImage(named: Self.appIconAsset) {
                        Image(uiImage: icon)
                            .resizable()
                            .interpolation(.high)
                            .scaledToFit()
                            .frame(width: 82, height: 82)
                            .clipShape(RoundedRectangle(cornerRadius: 19, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 19, style: .continuous)
                                    .strokeBorder(Color.white.opacity(0.95), lineWidth: 2)
                            )
                            .shadow(color: Color.black.opacity(0.14), radius: 4, x: 0, y: 2)
                    }

                    VStack(alignment: .leading, spacing: 5) {
                        Text(verbatim: cardLanguage == .en ? headerName.replacingOccurrences(of: " ", with: "\n") : headerName)
                            .font(.system(size: cardLanguage == .en ? 31 : 35, weight: .heavy, design: .rounded))
                            .foregroundStyle(palette.textTitle)
                            .lineLimit(cardLanguage == .en ? 2 : 1)
                            .minimumScaleFactor(0.75)
                            .fixedSize(horizontal: false, vertical: true)

                        HStack(spacing: 5) {
                            Image(systemName: "pawprint.fill")
                            Text(title)
                            Image(systemName: "pawprint.fill")
                        }
                        .font(.system(size: 15, weight: .bold, design: .rounded))
                        .foregroundStyle(palette.textPrimary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }

                HStack(spacing: 6) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 13, weight: .bold))
                    Text(verbatim: Self.searchText(for: cardLanguage))
                        .font(.system(size: 15, weight: .bold, design: .rounded))
                        .lineLimit(2)
                        .minimumScaleFactor(0.8)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .foregroundStyle(palette.textTitle)
                .padding(.horizontal, 6)
                .padding(.vertical, 10)
                .frame(maxWidth: .infinity)
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(palette.cardBgSecondary)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(palette.heroBannerBorder, lineWidth: 1)
                )
            }

            ZStack {
                Circle()
                    .fill(palette.cardBgSecondary)
                    .frame(width: 132, height: 132)
                if let mascot {
                    Image(uiImage: mascot)
                        .resizable()
                        .scaledToFit()
                        .frame(width: 132, height: 132)
                }
                Image(systemName: "sparkles")
                    .font(.system(size: 25, weight: .semibold))
                    .foregroundStyle(palette.primaryButtonBottom)
                    .offset(x: -104, y: -28)
                Image(systemName: "heart.fill")
                    .font(.system(size: 22))
                    .foregroundStyle(palette.accentPink)
                    .offset(x: 104, y: 22)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 132)

            VStack(spacing: 7) {
                Text(codeLabel)
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .foregroundStyle(palette.textPrimary)
                Text(code)
                    .font(.system(size: 44, weight: .black, design: .monospaced))
                    .tracking(2)
                    .foregroundStyle(palette.textTitle)
                    .lineLimit(1)
                    .minimumScaleFactor(0.35)
                    .frame(maxWidth: .infinity)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 16)
            .frame(maxWidth: .infinity)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(palette.cardBgSecondary)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .strokeBorder(palette.primaryButtonBottom, style: StrokeStyle(lineWidth: 2, dash: [7, 5]))
            )

            Text(message)
                .font(.system(size: 17, weight: .semibold, design: .rounded))
                .foregroundStyle(palette.textPrimary)
                .multilineTextAlignment(.center)
                .lineSpacing(4)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity)
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 24)
        .frame(width: 324)
        .background(
            ZStack {
                RoundedRectangle(cornerRadius: 24, style: .continuous).fill(palette.bgTop)
                RoundedRectangle(cornerRadius: 24, style: .continuous).fill(palette.cardBg)
            }
        )
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .strokeBorder(palette.heroBannerBorder, lineWidth: 1.5)
        )
        .padding(18)
        .frame(width: 360)
        .background(
            ZStack {
                Color(palette.isDark ? .black : .white)
                LinearGradient(colors: [palette.bgTop, palette.bgBottom], startPoint: .topLeading, endPoint: .bottomTrailing)
            }
        )
        .environment(\.colorScheme, palette.isDark ? .dark : .light)
        .environment(\.dynamicTypeSize, .large)
    }

    @MainActor
    func renderImage() -> UIImage? {
        let renderer = ImageRenderer(content: self)
        renderer.scale = 3
        renderer.proposedSize = ProposedViewSize(width: 360, height: nil)
        renderer.isOpaque = true
        return renderer.uiImage
    }

    private static func trimTransparentEdges(_ image: UIImage) -> UIImage {
        guard let cg = image.cgImage else { return image }
        let w = 128
        let h = max(1, Int((Double(cg.height) / Double(cg.width) * Double(w)).rounded()))
        var pixels = [UInt8](repeating: 0, count: w * h * 4)
        let drawn = pixels.withUnsafeMutableBytes { buffer -> Bool in
            guard let ctx = CGContext(
                data: buffer.baseAddress, width: w, height: h, bitsPerComponent: 8,
                bytesPerRow: w * 4, space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ) else { return false }
            ctx.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))
            return true
        }
        guard drawn else { return image }
        var minX = w, minY = h, maxX = -1, maxY = -1
        for y in 0..<h {
            for x in 0..<w where pixels[(y * w + x) * 4 + 3] > 12 {
                minX = min(minX, x); maxX = max(maxX, x)
                minY = min(minY, y); maxY = max(maxY, y)
            }
        }
        guard maxX >= minX, maxY >= minY else { return image }
        let sx = Double(cg.width) / Double(w)
        let sy = Double(cg.height) / Double(h)
        let rect = CGRect(
            x: Double(max(0, minX - 1)) * sx,
            y: Double(max(0, minY - 1)) * sy,
            width: Double(min(w - 1, maxX + 1) - max(0, minX - 1) + 1) * sx,
            height: Double(min(h - 1, maxY + 1) - max(0, minY - 1) + 1) * sy
        ).intersection(CGRect(x: 0, y: 0, width: cg.width, height: cg.height)).integral
        guard let cropped = cg.cropping(to: rect) else { return image }
        return UIImage(cgImage: cropped, scale: 1, orientation: .up)
    }
}

@MainActor
enum InviteImageSharer {
    static func makeActivityController(image: UIImage) -> UIActivityViewController {
        // WeChat's iOS share extension accepts images. Do not add plain-text items.
        UIActivityViewController(activityItems: [image], applicationActivities: nil)
    }

    @discardableResult
    static func present(image: UIImage, clipboardText: String, toast: String) -> Bool {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let scene = scenes.first(where: { $0.activationState == .foregroundActive }) ?? scenes.first
        guard let window = scene?.windows.first(where: { $0.isKeyWindow }) ?? scene?.windows.first,
              var top = window.rootViewController else { return false }
        while let presented = top.presentedViewController {
            top = presented
        }
        guard !(top is UIActivityViewController) else { return false }

        let activity = makeActivityController(image: image)
        if let popover = activity.popoverPresentationController {
            popover.sourceView = top.view
            popover.sourceRect = CGRect(x: top.view.bounds.midX, y: top.view.bounds.midY, width: 1, height: 1)
            popover.permittedArrowDirections = []
        }
        UIPasteboard.general.string = clipboardText
        top.present(activity, animated: true)
        showToast(toast, in: window)
        return true
    }

    private static func showToast(_ text: String, in window: UIWindow) {
        let tag = 88421
        window.viewWithTag(tag)?.removeFromSuperview()

        let container = UIView()
        container.tag = tag
        container.isUserInteractionEnabled = false
        container.backgroundColor = UIColor(red: 0.25, green: 0.17, blue: 0.13, alpha: 0.94)
        container.layer.cornerRadius = 18
        container.translatesAutoresizingMaskIntoConstraints = false

        let label = UILabel()
        label.text = text
        label.textColor = .white
        label.font = .systemFont(ofSize: 14, weight: .semibold)
        label.numberOfLines = 0
        label.textAlignment = .center
        label.accessibilityIdentifier = "invite.share.toast"
        label.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(label)
        window.addSubview(container)
        NSLayoutConstraint.activate([
            container.centerXAnchor.constraint(equalTo: window.centerXAnchor),
            container.topAnchor.constraint(equalTo: window.safeAreaLayoutGuide.topAnchor, constant: 8),
            container.leadingAnchor.constraint(greaterThanOrEqualTo: window.leadingAnchor, constant: 20),
            container.trailingAnchor.constraint(lessThanOrEqualTo: window.trailingAnchor, constant: -20),
            label.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 16),
            label.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -16),
            label.topAnchor.constraint(equalTo: container.topAnchor, constant: 10),
            label.bottomAnchor.constraint(equalTo: container.bottomAnchor, constant: -10)
        ])
        UIAccessibility.post(notification: .announcement, argument: text)
        DispatchQueue.main.asyncAfter(deadline: .now() + 3.5) { [weak container] in
            guard let container else { return }
            UIView.animate(withDuration: 0.25, animations: { container.alpha = 0 }) { _ in
                container.removeFromSuperview()
            }
        }
    }
}
