import SwiftUI
import UIKit

// MARK: - Ticket Border Style Visual Spec

private struct TicketBorderVisual {
    let style: TicketBorderStyle
    let paperColor: Color
    let outerStroke: Color
    let innerStroke: Color
    let stampTint: Color
    let tapeTint: Color
    let hasNotches: Bool
    let hasTopTape: Bool
    let isStripedTape: Bool
    let hasDoubleFrame: Bool
    let hasCornerDots: Bool
    let isDashedBorder: Bool
    let accentSymbol: String

    static func spec(for style: TicketBorderStyle, category: TicketCategory, palette: ThemePalette) -> TicketBorderVisual {
        switch style {
        case .vintageRail:
            return TicketBorderVisual(
                style: style,
                paperColor: Color(hex: "#F6EBD7"),
                outerStroke: Color(hex: "#C59756"),
                innerStroke: Color(hex: "#D9B67E"),
                stampTint: Color(hex: "#C44B3F"),
                tapeTint: Color(hex: "#D4A86A"),
                hasNotches: true,
                hasTopTape: true,
                isStripedTape: false,
                hasDoubleFrame: true,
                hasCornerDots: false,
                isDashedBorder: false,
                accentSymbol: "tram.fill"
            )
        case .shrineStamp:
            return TicketBorderVisual(
                style: style,
                paperColor: Color(hex: "#FFFBF2"),
                outerStroke: Color(hex: "#C94646"),
                innerStroke: Color(hex: "#D7A857"),
                stampTint: Color(hex: "#C63A3A"),
                tapeTint: Color(hex: "#D96A6A"),
                hasNotches: false,
                hasTopTape: false,
                isStripedTape: false,
                hasDoubleFrame: true,
                hasCornerDots: true,
                isDashedBorder: false,
                accentSymbol: "sparkles"
            )
        case .cafeScrap:
            return TicketBorderVisual(
                style: style,
                paperColor: Color(hex: "#FDF7EE"),
                outerStroke: Color(hex: "#E09AA8"),
                innerStroke: Color(hex: "#9EC8B4"),
                stampTint: Color(hex: "#9E6B4F"),
                tapeTint: category == .cafe ? Color(hex: "#9EC8B4") : Color(hex: "#EDA5B5"),
                hasNotches: false,
                hasTopTape: true,
                isStripedTape: true,
                hasDoubleFrame: false,
                hasCornerDots: false,
                isDashedBorder: true,
                accentSymbol: "pawprint.fill"
            )
        case .cleanStub:
            return TicketBorderVisual(
                style: style,
                paperColor: Color.white,
                outerStroke: palette.cardBorder.opacity(0.9),
                innerStroke: palette.primaryButtonBottom.opacity(0.35),
                stampTint: palette.primaryButtonBottom,
                tapeTint: palette.accentGold,
                hasNotches: true,
                hasTopTape: false,
                isStripedTape: false,
                hasDoubleFrame: false,
                hasCornerDots: false,
                isDashedBorder: false,
                accentSymbol: "ticket.fill"
            )
        }
    }
}

// MARK: - Ticket Stub Shape & Journal Decorations

struct TicketStubShape: InsettableShape {
    var cornerRadius: CGFloat = 14
    var notchRadius: CGFloat = 9
    var notchRatio: CGFloat = 0.5
    var insetAmount: CGFloat = 0

    func inset(by amount: CGFloat) -> some InsettableShape {
        var copy = self
        copy.insetAmount += amount
        return copy
    }

    func path(in rawRect: CGRect) -> Path {
        let rect = rawRect.insetBy(dx: insetAmount, dy: insetAmount)
        let r = min(cornerRadius, rect.width * 0.2, rect.height * 0.2)
        let nr = min(notchRadius, rect.height * 0.18)
        let minY = rect.minY + r + nr + 2
        let maxY = rect.maxY - r - nr - 2
        let ny = minY < maxY ? min(max(minY, rect.minY + rect.height * notchRatio), maxY) : rect.midY

        var p = Path()
        p.move(to: CGPoint(x: rect.minX + r, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX - r, y: rect.minY))
        p.addArc(
            center: CGPoint(x: rect.maxX - r, y: rect.minY + r),
            radius: r,
            startAngle: .degrees(-90),
            endAngle: .degrees(0),
            clockwise: false
        )
        if nr > 0.5 {
            p.addLine(to: CGPoint(x: rect.maxX, y: ny - nr))
            p.addArc(
                center: CGPoint(x: rect.maxX, y: ny),
                radius: nr,
                startAngle: .degrees(-90),
                endAngle: .degrees(90),
                clockwise: true
            )
        }
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - r))
        p.addArc(
            center: CGPoint(x: rect.maxX - r, y: rect.maxY - r),
            radius: r,
            startAngle: .degrees(0),
            endAngle: .degrees(90),
            clockwise: false
        )
        p.addLine(to: CGPoint(x: rect.minX + r, y: rect.maxY))
        p.addArc(
            center: CGPoint(x: rect.minX + r, y: rect.maxY - r),
            radius: r,
            startAngle: .degrees(90),
            endAngle: .degrees(180),
            clockwise: false
        )
        if nr > 0.5 {
            p.addLine(to: CGPoint(x: rect.minX, y: ny + nr))
            p.addArc(
                center: CGPoint(x: rect.minX, y: ny),
                radius: nr,
                startAngle: .degrees(90),
                endAngle: .degrees(270),
                clockwise: true
            )
        }
        p.addLine(to: CGPoint(x: rect.minX, y: rect.minY + r))
        p.addArc(
            center: CGPoint(x: rect.minX + r, y: rect.minY + r),
            radius: r,
            startAngle: .degrees(180),
            endAngle: .degrees(270),
            clockwise: false
        )
        p.closeSubpath()
        return p
    }
}

struct WashiTapeStrip: View {
    var tint: Color
    var striped: Bool = false
    var angle: Double = -2.2
    var width: CGFloat = 78
    var height: CGFloat = 17

    var body: some View {
        ZStack {
            Rectangle()
                .fill(tint.opacity(0.68))
            if striped {
                HStack(spacing: 6) {
                    ForEach(0..<10, id: \.self) { _ in
                        Rectangle()
                            .fill(Color.white.opacity(0.45))
                            .frame(width: 3, height: height + 10)
                            .rotationEffect(.degrees(22))
                    }
                }
                .clipped()
            } else {
                HStack(spacing: 8) {
                    ForEach(0..<6, id: \.self) { _ in
                        Circle()
                            .fill(Color.white.opacity(0.42))
                            .frame(width: 3.5, height: 3.5)
                    }
                }
            }
        }
        .frame(width: width, height: height)
        .overlay(
            Rectangle()
                .stroke(Color.white.opacity(0.4), lineWidth: 0.7)
        )
        .rotationEffect(.degrees(angle))
        .shadow(color: Color.black.opacity(0.08), radius: 2, y: 1)
        .allowsHitTesting(false)
    }
}

struct TicketCornerStamp: View {
    var date: Date
    var tint: Color
    var style: TicketBorderStyle = .vintageRail

    private var shortDate: String {
        let f = DateFormatter()
        f.dateFormat = "yy.MM.dd"
        return f.string(from: date)
    }

    var body: some View {
        Group {
            if style == .shrineStamp {
                // Red-gold square goshuin-inspired seal
                VStack(spacing: 1) {
                    Text(L10n.ticketStampLabel)
                        .font(.system(size: 8.5, weight: .black, design: .serif))
                        .foregroundStyle(tint)
                    Rectangle()
                        .fill(Color(hex: "#D7A857").opacity(0.75))
                        .frame(width: 28, height: 1)
                    Text(shortDate)
                        .font(.system(size: 6.5, weight: .bold, design: .monospaced))
                        .foregroundStyle(tint.opacity(0.92))
                }
                .frame(width: 44, height: 44)
                .overlay(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .stroke(tint.opacity(0.82), lineWidth: 1.8)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .stroke(Color(hex: "#D7A857").opacity(0.75), lineWidth: 0.9)
                        .padding(3)
                )
                .rotationEffect(.degrees(-5))
                .opacity(0.88)
            } else if style == .cafeScrap {
                // Cute cafe paw stamp
                VStack(spacing: 1) {
                    Image(systemName: "pawprint.fill")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(tint)
                    Text(shortDate)
                        .font(.system(size: 6.5, weight: .bold, design: .monospaced))
                        .foregroundStyle(tint.opacity(0.9))
                }
                .frame(width: 44, height: 44)
                .overlay(
                    Circle()
                        .stroke(tint.opacity(0.75), style: StrokeStyle(lineWidth: 1.3, dash: [3, 2]))
                )
                .rotationEffect(.degrees(-8))
                .opacity(0.88)
            } else {
                // Classic circular railway postmark stamp
                ZStack {
                    Circle()
                        .stroke(tint.opacity(0.78), lineWidth: 1.6)
                    Circle()
                        .stroke(tint.opacity(0.5), style: StrokeStyle(lineWidth: 0.8, dash: [2.5, 2]))
                        .padding(3)
                    VStack(spacing: 1) {
                        Text(L10n.ticketStampLabel)
                            .font(.system(size: 8.5, weight: .black, design: .rounded))
                            .foregroundStyle(tint)
                        Rectangle()
                            .fill(tint.opacity(0.45))
                            .frame(width: 26, height: 0.8)
                        Text(shortDate)
                            .font(.system(size: 6.5, weight: .bold, design: .monospaced))
                            .foregroundStyle(tint.opacity(0.9))
                    }
                }
                .frame(width: 46, height: 46)
                .rotationEffect(.degrees(-10))
                .opacity(0.86)
            }
        }
        .allowsHitTesting(false)
    }
}

// MARK: - Ticket photo rotation (Build 10)

extension UIImage {
    /// Returns a new bitmap rotated clockwise by quarterTurns x 90 degrees, with real pixels
    /// rewritten (so imageOrientation == .up). Saving it keeps the chosen direction
    /// everywhere: ticket list, detail sheet and long-image export.
    func rotatedClockwise(quarterTurns: Int) -> UIImage {
        let turns = ((quarterTurns % 4) + 4) % 4
        let uprightImage = PhotoImportService.upright(self)
        guard turns != 0, let cgImage = uprightImage.cgImage else { return uprightImage }
        // .right = rotated 90 clockwise when drawn, .down = 180, .left = 270 clockwise.
        let orientation: UIImage.Orientation = turns == 1 ? .right : (turns == 2 ? .down : .left)
        let oriented = UIImage(cgImage: cgImage, scale: uprightImage.scale, orientation: orientation)
        let targetSize = oriented.size
        let format = UIGraphicsImageRendererFormat()
        format.scale = uprightImage.scale
        format.opaque = false
        return UIGraphicsImageRenderer(size: targetSize, format: format).image { _ in
            oriented.draw(in: CGRect(origin: .zero, size: targetSize))
        }
    }
}

enum TicketPhotoFit {
    /// Real width / height of the illustrated frame's photo window, in pixels.
    static func holeAspect(for style: TicketBorderStyle) -> CGFloat {
        let art = style.frameArt
        guard art.holeH > 0 else { return 1 }
        return (art.holeW * art.aspect) / art.holeH
    }

    /// How much of the window a scaledToFit image covers (0...1).
    private static func coverage(imageAspect: CGFloat, holeAspect: CGFloat) -> CGFloat {
        guard imageAspect > 0, holeAspect > 0 else { return 0 }
        return min(imageAspect / holeAspect, holeAspect / imageAspect)
    }

    /// Picks 0 or 1 quarter turn so the ticket fills as much of the photo window as possible.
    /// Build 9 windows are portrait (aspect about 0.82-0.91), so a landscape ticket is turned
    /// upright; with a landscape window a portrait ticket would be turned sideways.
    static func autoQuarterTurns(for image: UIImage, style: TicketBorderStyle) -> Int {
        let size = image.size
        guard size.width > 1, size.height > 1 else { return 0 }
        let hole = holeAspect(for: style)
        let aspect = size.width / size.height
        let keep = coverage(imageAspect: aspect, holeAspect: hole)
        let turned = coverage(imageAspect: 1 / aspect, holeAspect: hole)
        // Only turn when it clearly fills more (near-square photos stay as they are).
        return turned > keep + 0.03 ? 1 : 0
    }
}

// MARK: - Illustrated ticket frame art (Build 9 hand-painted PNG frames)

struct TicketFrameArt {
    let assetName: String
    /// width / height of the PNG
    let aspect: CGFloat
    /// photo window rect, normalized to the PNG size
    let holeX: CGFloat
    let holeY: CGFloat
    let holeW: CGFloat
    let holeH: CGFloat

    var holeBottom: CGFloat { holeY + holeH }
}

extension TicketBorderStyle {
    var frameArt: TicketFrameArt {
        switch self {
        case .vintageRail:
            return TicketFrameArt(assetName: "ticket_frame_vintage_rail", aspect: 1152.0 / 864.0,
                                  holeX: 0.0877, holeY: 0.1944, holeW: 0.8255, holeH: 0.5961)
        case .shrineStamp:
            return TicketFrameArt(assetName: "ticket_frame_shrine_stamp", aspect: 1152.0 / 864.0,
                                  holeX: 0.0877, holeY: 0.1944, holeW: 0.8255, holeH: 0.5961)
        case .cafeScrap:
            return TicketFrameArt(assetName: "ticket_frame_cafe_scrap", aspect: 1152.0 / 864.0,
                                  holeX: 0.0877, holeY: 0.1944, holeW: 0.8255, holeH: 0.5961)
        case .cleanStub:
            return TicketFrameArt(assetName: "ticket_frame_clean_stub", aspect: 1152.0 / 864.0,
                                  holeX: 0.0877, holeY: 0.1944, holeW: 0.8255, holeH: 0.5961)
        }
    }
}

/// Lays out the photo/camera content inside the transparent window of an illustrated
/// ticket frame PNG, draws the frame on top, and puts the caption on the paper strip
/// below the window. The view keeps the PNG aspect ratio.
struct IllustratedTicketFrame<WindowContent: View, Caption: View>: View {
    let style: TicketBorderStyle
    /// Optional replacement frame PNG with the same size, alpha and photo window (home collage skin frames).
    var frameAssetOverride: String? = nil
    @ViewBuilder let windowContent: () -> WindowContent
    @ViewBuilder let caption: () -> Caption

    var body: some View {
        let art = style.frameArt
        Color.clear
            .aspectRatio(art.aspect, contentMode: .fit)
            .overlay {
                GeometryReader { geo in
                    let w = geo.size.width
                    let h = geo.size.height
                    let holeW = w * art.holeW
                    let holeH = h * art.holeH
                    let stripTop = h * art.holeBottom
                    let stripH = max(h - stripTop, 1)
                    ZStack(alignment: .topLeading) {
                        // Paper backing behind the window (visible around scaledToFit photos)
                        Rectangle()
                            .fill(Color(hex: "#FBF6EC"))
                            .frame(width: holeW + 2, height: holeH + 2)
                            .offset(x: w * art.holeX - 1, y: h * art.holeY - 1)

                        windowContent()
                            .frame(width: holeW, height: holeH)
                            .clipped()
                            .offset(x: w * art.holeX, y: h * art.holeY)

                        Image(frameAssetOverride ?? art.assetName)
                            .resizable()
                            .interpolation(.high)
                            .frame(width: w, height: h)
                            .allowsHitTesting(false)

                        caption()
                            .frame(width: holeW * 0.96, height: stripH * 0.84)
                            .position(x: w * (art.holeX + art.holeW / 2), y: stripTop + stripH * 0.50)
                    }
                    .frame(width: w, height: h, alignment: .topLeading)
                }
            }
            .shadow(color: Color.black.opacity(0.14), radius: 8, y: 4)
    }
}

// MARK: - Ticket Border Style Thumbnail (for 4-style picker)

struct TicketBorderThumbnail: View {
    @EnvironmentObject private var theme: ThemeManager
    let style: TicketBorderStyle
    let category: TicketCategory
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 5) {
                Image(style.frameArt.assetName)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .frame(maxWidth: .infinity)
                    .frame(height: 84)
                    .padding(.vertical, 4)
                    .padding(.horizontal, 3)
                    .background(
                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                            .fill(selected ? theme.palette.cardBg : theme.palette.cardBgSecondary.opacity(0.85))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                            .stroke(
                                selected ? theme.palette.primaryButtonBottom : theme.palette.cardBorder.opacity(0.75),
                                lineWidth: selected ? 2.4 : 1
                            )
                    )
                    .overlay(alignment: .topTrailing) {
                        if selected {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.system(size: 14, weight: .bold))
                                .foregroundStyle(theme.palette.primaryButtonBottom)
                                .background(Circle().fill(Color.white))
                                .offset(x: 3, y: -3)
                        }
                    }

                Text(L10n.ticketBorderStyle(style))
                    .font(.system(size: 10.5, weight: selected ? .heavy : .bold, design: .rounded))
                    .foregroundStyle(selected ? theme.palette.primaryButtonBottom : theme.palette.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("ticket.border.\(style.rawValue)")
    }
}

// MARK: - Decorative Ticket Card (renders all 4 border styles)

struct DecorativeTicketCard: View {
    @EnvironmentObject private var theme: ThemeManager
    var ticket: TicketStub
    var photo: UIImage?
    var tiltDegrees: Double = 0
    var isDetail: Bool = false
    /// The editor preview keeps the selected ticket border so each choice remains distinguishable.
    var usesSkinStationery: Bool = true

    private var hasPhoto: Bool { photo != nil }
    private var borderStyle: TicketBorderStyle { ticket.resolvedBorderStyle }
    private var notchRatio: CGFloat { hasPhoto ? (isDetail ? 0.72 : 0.68) : 0.5 }

    var body: some View {
        let spec = TicketBorderVisual.spec(for: borderStyle, category: ticket.category, palette: theme.palette)
        let shape = TicketStubShape(
            cornerRadius: 16,
            notchRadius: spec.hasNotches ? 9 : 0,
            notchRatio: notchRatio
        )

        if let photo {
            illustratedPhotoCard(photo: photo, spec: spec)
        } else {
            legacyCard(photo: nil, spec: spec, shape: shape)
        }
    }

    /// Saved photo ticket rendered with the hand-painted PNG ticket frame.
    private func illustratedPhotoCard(photo: UIImage, spec: TicketBorderVisual) -> some View {
        IllustratedTicketFrame(style: borderStyle) {
            GeometryReader { geo in
                ZStack {
                    Color.black.opacity(0.04)
                    // Build 12: landscape photo window; the ticket photo fills it edge to edge.
                    Image(uiImage: photo)
                        .resizable()
                        .scaledToFill()
                        .frame(width: geo.size.width, height: geo.size.height)
                        .clipped()
                }
                .frame(width: geo.size.width, height: geo.size.height)
                .clipped()
            }
        } caption: {
            HStack(alignment: .center, spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(categoryHeader)
                        .font(.system(size: 9.5, weight: .heavy, design: .rounded))
                        .foregroundStyle(spec.stampTint.opacity(0.85))
                        .lineLimit(1)
                    Text(ticket.title.isEmpty ? L10n.homeTickets : ticket.title)
                        .font(.system(size: isDetail ? 18 : 15, weight: .heavy, design: .rounded))
                        .foregroundStyle(Color(hex: "#3E3028"))
                        .lineLimit(isDetail ? 2 : 1)
                        .minimumScaleFactor(0.7)
                    if !ticket.note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        Text(ticket.note)
                            .font(.system(size: 10.5, weight: .medium, design: .rounded))
                            .foregroundStyle(Color(hex: "#6B5A4C"))
                            .lineLimit(isDetail ? 2 : 1)
                            .minimumScaleFactor(0.8)
                    }
                    Text(detailLine)
                        .font(.system(size: 11, weight: .medium, design: .rounded))
                        .foregroundStyle(Color(hex: "#7A6A5E"))
                        .lineLimit(1)
                }
                Spacer(minLength: 4)
                TicketCornerStamp(date: ticket.date, tint: spec.stampTint, style: borderStyle)
            }
            .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: isDetail ? 360 : 300)
        .frame(maxWidth: .infinity)
        .padding(.top, 4)
        .rotationEffect(.degrees(tiltDegrees))
    }

    private func legacyCard(photo: UIImage?, spec: TicketBorderVisual, shape: TicketStubShape) -> some View {
        ZStack(alignment: .top) {
            VStack(spacing: 0) {
                if let photo {
                    ZStack {
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(Color.black.opacity(0.04))
                        Image(uiImage: photo)
                            .resizable()
                            .scaledToFit()
                            .frame(maxWidth: .infinity)
                            .frame(maxHeight: isDetail ? 360 : 182)
                            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                            .padding(5)
                    }
                    .padding(.horizontal, 14)
                    .padding(.top, 16)
                    .padding(.bottom, 10)

                    perforationLine(color: spec.outerStroke)
                        .padding(.horizontal, 14)

                    HStack(alignment: .center, spacing: 10) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(categoryHeader)
                                .font(.system(size: 9.5, weight: .heavy, design: .rounded))
                                .foregroundStyle(spec.stampTint.opacity(0.85))
                                .lineLimit(1)
                            Text(ticket.title.isEmpty ? L10n.homeTickets : ticket.title)
                                .font(.system(size: isDetail ? 18 : 15, weight: .heavy, design: .rounded))
                                .foregroundStyle(Color(hex: "#3E3028"))
                                .lineLimit(isDetail ? 2 : 1)
                            Text(detailLine)
                                .font(.system(size: 11, weight: .medium, design: .rounded))
                                .foregroundStyle(Color(hex: "#7A6A5E"))
                                .lineLimit(1)
                        }
                        Spacer(minLength: 6)
                        TicketCornerStamp(date: ticket.date, tint: spec.stampTint, style: borderStyle)
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 10)
                    .padding(.bottom, 14)
                } else {
                    HStack(spacing: 10) {
                        TicketListThumbnail(photo: photo, category: ticket.category, tapeAsset: ticketTapeAsset)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(categoryHeader)
                                .font(.system(size: 9.5, weight: .heavy, design: .rounded))
                                .foregroundStyle(spec.stampTint.opacity(0.85))
                                .lineLimit(1)
                            Text(ticket.title.isEmpty ? L10n.homeTickets : ticket.title)
                                .font(.system(size: isDetail ? 18 : 15, weight: .heavy, design: .rounded))
                                .foregroundStyle(Color(hex: "#3E3028"))
                                .lineLimit(isDetail ? 2 : 1)
                            Text(detailLine)
                                .font(.system(size: 11, weight: .medium, design: .rounded))
                                .foregroundStyle(Color(hex: "#7A6A5E"))
                                .lineLimit(1)
                        }
                        Spacer(minLength: 4)
                        verticalPerforation(color: usesSkinStationery ? CuteDecorKind.current(theme).ink.opacity(0.28) : spec.outerStroke)
                            .frame(width: 1, height: 48)
                            .padding(.horizontal, 2)
                        TicketCornerStamp(date: ticket.date, tint: spec.stampTint, style: borderStyle)
                    }
                    .padding(.horizontal, 15)
                    .padding(.vertical, 14)
                }
            }
            .background {
                if usesSkinStationery {
                    CuteCardDecoration(kind: CuteDecorKind.current(theme), radius: 16, compact: !isDetail)
                } else {
                    shape.fill(spec.paperColor)
                }
            }
            .overlay {
                if !usesSkinStationery {
                    ZStack {
                        shape.stroke(
                            spec.outerStroke.opacity(0.9),
                            style: spec.isDashedBorder
                                ? StrokeStyle(lineWidth: 1.4, dash: [5, 3])
                                : StrokeStyle(lineWidth: 1.35)
                        )
                        if spec.hasDoubleFrame {
                            shape
                                .inset(by: 4.5)
                                .stroke(spec.innerStroke.opacity(0.75), lineWidth: 1)
                        }
                        if spec.hasCornerDots {
                            VStack {
                                HStack {
                                    Circle().fill(spec.innerStroke).frame(width: 6, height: 6)
                                    Spacer()
                                    Circle().fill(spec.innerStroke).frame(width: 6, height: 6)
                                }
                                Spacer()
                                HStack {
                                    Circle().fill(spec.innerStroke).frame(width: 6, height: 6)
                                    Spacer()
                                    Circle().fill(spec.innerStroke).frame(width: 6, height: 6)
                                }
                            }
                            .padding(8)
                            .allowsHitTesting(false)
                        }
                    }
                }
            }
            .shadow(color: Color.black.opacity(0.11), radius: 7, y: 4)

            if usesSkinStationery && spec.hasTopTape {
                Image(ticketTapeAsset)
                    .resizable()
                    .interpolation(.high)
                    .frame(width: 78, height: 22)
                    .rotationEffect(.degrees(tiltDegrees >= 0 ? -2.4 : 2.1))
                    .offset(y: -10)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            } else if spec.hasTopTape {
                WashiTapeStrip(
                    tint: spec.tapeTint,
                    striped: spec.isStripedTape,
                    angle: tiltDegrees >= 0 ? -2.4 : 2.1
                )
                .offset(y: -8)
            }
        }
        .padding(.top, spec.hasTopTape ? 8 : 2)
        .rotationEffect(.degrees(tiltDegrees))
    }

// MARK: - Ticket list thumbnail

/// T-99: left thumbnail of a ticket list card. A scanned photo is shown as a small print in a
/// hand-drawn paper frame with a corner tape; without a photo, a hand-drawn category sticker
/// (train, torii, coffee cup, ticket stub) replaces the old unrelated cute icons.
struct TicketListThumbnail: View {
    var photo: UIImage?
    var category: TicketCategory
    var tapeAsset: String

    private var categoryAsset: String {
        switch category {
        case .train: return "ticket_cat_train"
        case .shrine: return "ticket_cat_shrine"
        case .cafe: return "ticket_cat_cafe"
        case .other: return "ticket_cat_other"
        }
    }

    var body: some View {
        Group {
            if let photo {
                ZStack(alignment: .topLeading) {
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .fill(Color(hex: "#FFFDF7"))
                        .frame(width: 58, height: 54)
                        .shadow(color: Color.black.opacity(0.14), radius: 2, y: 1)
                    Image(uiImage: photo)
                        .resizable()
                        .scaledToFill()
                        .frame(width: 50, height: 42)
                        .clipShape(RoundedRectangle(cornerRadius: 2, style: .continuous))
                        .offset(x: 4, y: 4)
                    Image(tapeAsset)
                        .resizable()
                        .interpolation(.high)
                        .frame(width: 26, height: 8)
                        .rotationEffect(.degrees(-40))
                        .offset(x: -5, y: 3)
                }
                .frame(width: 58, height: 54)
                .rotationEffect(.degrees(-2))
            } else {
                Image(categoryAsset)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .frame(width: 54, height: 50)
                    .frame(width: 58, height: 54)
            }
        }
        .accessibilityHidden(true)
    }
}

    private var ticketTapeAsset: String {
        switch CuteDecorKind.current(theme) {
        case .spring: return "tape_pink_animeGirl"
        case .summer: return "tape_blue_summer"
        case .autumn: return "tape_blue_autumn"
        case .winter: return "tape_pink_winter"
        case .animeGirl: return "tape_pink_animeGirl"
        case .animeBoy: return "tape_blue_animeBoy"
        case .custom: return "tape_kraft"
        }
    }

    private func perforationLine(color: Color) -> some View {
        GeometryReader { geo in
            Path { path in
                path.move(to: CGPoint(x: 0, y: 0.5))
                path.addLine(to: CGPoint(x: geo.size.width, y: 0.5))
            }
            .stroke(color.opacity(0.55), style: StrokeStyle(lineWidth: 1.1, dash: [5, 4]))
        }
        .frame(height: 1.5)
    }

    private func verticalPerforation(color: Color) -> some View {
        GeometryReader { geo in
            Path { path in
                path.move(to: CGPoint(x: 0.5, y: 0))
                path.addLine(to: CGPoint(x: 0.5, y: geo.size.height))
            }
            .stroke(color.opacity(0.55), style: StrokeStyle(lineWidth: 1.1, dash: [4, 3]))
        }
    }

    private var categoryHeader: String {
        let cat = L10n.ticketCategory(ticket.category)
        let pref = ticket.prefectureCode.flatMap { PrefectureCatalog.prefecture(code: $0)?.shortName } ?? ""
        return pref.isEmpty ? cat : "\(cat) · \(pref)"
    }

    private var detailLine: String {
        var parts: [String] = []
        if !ticket.subtitle.isEmpty { parts.append(ticket.subtitle) }
        if let amount = ticket.amountJPY { parts.append("¥\(amount)") }
        if parts.isEmpty { parts.append(EXIFDate.dayString(ticket.date)) }
        return parts.joined(separator: " · ")
    }
}

// MARK: - Live Framed Ticket Stage (shared by live viewfinder & captured review)

private struct TicketCornerBrackets: View {
    var color: Color = .white

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            let len: CGFloat = 22
            let inset: CGFloat = 14
            Path { p in
                // Top-left
                p.move(to: CGPoint(x: inset, y: inset + len))
                p.addLine(to: CGPoint(x: inset, y: inset))
                p.addLine(to: CGPoint(x: inset + len, y: inset))
                // Top-right
                p.move(to: CGPoint(x: w - inset - len, y: inset))
                p.addLine(to: CGPoint(x: w - inset, y: inset))
                p.addLine(to: CGPoint(x: w - inset, y: inset + len))
                // Bottom-left
                p.move(to: CGPoint(x: inset, y: h - inset - len))
                p.addLine(to: CGPoint(x: inset, y: h - inset))
                p.addLine(to: CGPoint(x: inset + len, y: h - inset))
                // Bottom-right
                p.move(to: CGPoint(x: w - inset - len, y: h - inset))
                p.addLine(to: CGPoint(x: w - inset, y: h - inset))
                p.addLine(to: CGPoint(x: w - inset, y: h - inset - len))
            }
            .stroke(color.opacity(0.88), style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
            .shadow(color: Color.black.opacity(0.35), radius: 2, y: 1)
        }
        .allowsHitTesting(false)
    }
}

private struct FramedTicketStage<WindowContent: View>: View {
    @EnvironmentObject private var theme: ThemeManager
    let borderStyle: TicketBorderStyle
    let category: TicketCategory
    let title: String
    let date: Date
    var note: String = ""
    var showsEditHint: Bool = false
    var isReadingText: Bool = false
    @ViewBuilder let windowContent: () -> WindowContent

    var body: some View {
        let spec = TicketBorderVisual.spec(for: borderStyle, category: category, palette: theme.palette)
        IllustratedTicketFrame(style: borderStyle) {
            windowContent()
        } caption: {
            HStack(alignment: .center, spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 4) {
                        Text(L10n.ticketCategory(category))
                            .font(.system(size: 10, weight: .heavy, design: .rounded))
                            .foregroundStyle(spec.stampTint.opacity(0.88))
                        if isReadingText {
                            ProgressView()
                                .controlSize(.mini)
                            Text(L10n.ticketReadingText)
                                .font(.system(size: 9, weight: .semibold, design: .rounded))
                                .foregroundStyle(Color(hex: "#7A6A5E"))
                                .lineLimit(1)
                        }
                    }
                    Text(title.isEmpty ? L10n.homeTickets : title)
                        .font(.system(size: 15, weight: .heavy, design: .rounded))
                        .foregroundStyle(Color(hex: "#3E3028"))
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    if !note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        Text(note)
                            .font(.system(size: 10.5, weight: .medium, design: .rounded))
                            .foregroundStyle(Color(hex: "#6B5A4C"))
                            .lineLimit(2)
                            .minimumScaleFactor(0.8)
                    }
                    Text(EXIFDate.dayString(date))
                        .font(.system(size: 10.5, weight: .medium, design: .rounded))
                        .foregroundStyle(Color(hex: "#7A6A5E"))
                }
                Spacer(minLength: 4)
                VStack(alignment: .trailing, spacing: 3) {
                    if showsEditHint {
                        Image(systemName: "pencil.circle.fill")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(spec.stampTint.opacity(0.75))
                            .accessibilityLabel(L10n.ticketEditInfo)
                    }
                    TicketCornerStamp(date: date, tint: spec.stampTint, style: borderStyle)
                }
            }
            .minimumScaleFactor(0.7)
        }
    }
}

// MARK: - Ticket info editor (opened by tapping the caption area)

struct TicketInfoEditorSheet: View {
    @EnvironmentObject private var theme: ThemeManager
    @Environment(\.dismiss) private var dismiss
    @Binding var title: String
    @Binding var category: TicketCategory
    @Binding var note: String

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField(L10n.ticketTitlePlaceholder, text: $title)
                    Picker(L10n.ticketAll, selection: $category) {
                        ForEach(TicketCategory.allCases) { item in
                            Text(L10n.ticketCategory(item)).tag(item)
                        }
                    }
                    .pickerStyle(.menu)
                    TextField(L10n.ticketNotePlaceholder, text: $note, axis: .vertical)
                        .lineLimit(1...3)
                }
            }
            .navigationTitle(L10n.ticketEditInfo)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(L10n.commonDone) { dismiss() }
                        .fontWeight(.bold)
                }
            }
        }
        .presentationDetents([.medium])
    }
}

// MARK: - Live Camera Framed Ticket Capture View

struct TicketCameraCaptureView: View {
    @EnvironmentObject private var store: LocalStore
    @EnvironmentObject private var theme: ThemeManager
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase

    var initialPhoto: UIImage?

    @StateObject private var camera = LiveCameraController()
    @State private var borderStyle: TicketBorderStyle = .vintageRail
    @State private var category: TicketCategory = .train
    @State private var title: String = ""
    @State private var note: String = ""
    @State private var date: Date = Date()

    @State private var originalPhoto: UIImage?
    @State private var croppedPhoto: UIImage?
    @State private var useAutoCrop = true
    @State private var didDetectBorder = false
    @State private var isCropping = false
    @State private var showLibrary = false
    @State private var hasLoadedInitial = false
    @State private var rotationQuarterTurns = 0
    @State private var userAdjustedRotation = false
    @State private var isReadingText = false
    @State private var userEditedInfo = false
    @State private var showInfoEditor = false
    @State private var textReadToken = 0

    private var showsLiveCamera: Bool {
        originalPhoto == nil
    }

    /// Cropped or original photo, before rotation.
    private var basePhoto: UIImage? {
        if useAutoCrop, let croppedPhoto {
            return croppedPhoto
        }
        return originalPhoto
    }

    /// Photo actually shown and saved, rotated by the chosen quarter turns.
    private var effectivePhoto: UIImage? {
        guard let base = basePhoto else { return nil }
        let turns = ((rotationQuarterTurns % 4) + 4) % 4
        if turns == 0 { return base }
        return base.rotatedClockwise(quarterTurns: turns)
    }

    /// Re-applies the automatic best-fit direction unless the user rotated manually.
    private func refreshAutoRotation() {
        guard !userAdjustedRotation else { return }
        guard let base = basePhoto else {
            rotationQuarterTurns = 0
            return
        }
        withAnimation(.spring(response: 0.32, dampingFraction: 0.85)) {
            rotationQuarterTurns = TicketPhotoFit.autoQuarterTurns(for: base, style: borderStyle)
        }
    }

    private func rotateTicketClockwise() {
        userAdjustedRotation = true
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        withAnimation(.spring(response: 0.32, dampingFraction: 0.82)) {
            rotationQuarterTurns = (rotationQuarterTurns + 1) % 4
        }
        // Re-read the text in the new direction (keeps user edits).
        if !isCropping { recognizeTicketText() }
    }

    var body: some View {
        // NOTE: AppCanvas() calls .ignoresSafeArea() internally. If it sits inside a ZStack
        // next to the content, the whole ZStack expands under the status bar / home indicator.
        // Putting it in .background keeps the foreground layout inside the safe area.
        GeometryReader { geo in
            let availW = geo.size.width
            let availH = geo.size.height
            let stageW = max(min(availW - 36, 350), 200)
            let liveStageH = min(max(availH * 0.46, 260), 420)
            // Build 11: the big input form is gone, so the ticket card gets the free space.
            let reviewStageH = max(availH - 318, 260)

            Group {
                if showsLiveCamera {
                    VStack(spacing: 10) {
                        topBar
                        ticketStage(width: stageW, height: liveStageH)
                        borderPickerStrip
                        Spacer(minLength: 4)
                        liveCameraControls
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                    .padding(.bottom, 10)
                } else {
                    VStack(spacing: 10) {
                        topBar
                        ticketStage(width: stageW, height: reviewStageH, editableCaption: true)
                        reviewToolRow
                        borderPickerStrip
                        Spacer(minLength: 0)
                        reviewAndSaveControls
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                    .padding(.bottom, 10)
                }
            }
            .frame(width: availW, height: availH, alignment: .top)
        }
        .background(
            AppCanvas()
                .ignoresSafeArea()
                .allowsHitTesting(false)
        )
        .onAppear {
            if !hasLoadedInitial {
                hasLoadedInitial = true
                if let initialPhoto {
                    handleCapturedPhoto(initialPhoto)
                } else if ProcessInfo.processInfo.arguments.contains("-UITEST_TICKET_PREVIEW"),
                          let sample = UIImage(named: "demo_tokyo") {
                    // Simulator has no camera, so screenshot tests open the post-capture preview
                    // with a bundled sample photo. Only active when the test passes this argument.
                    handleCapturedPhoto(sample)
                }
            }
            camera.updateBeauty(.off)
            if showsLiveCamera {
                camera.start()
            }
        }
        .onDisappear {
            camera.stop()
        }
        .onChange(of: scenePhase) { phase in
            if phase == .active {
                if showsLiveCamera { camera.start() }
            } else {
                camera.stop()
            }
        }
        .onChange(of: showsLiveCamera) { live in
            if live {
                camera.start()
            } else {
                camera.stop()
            }
        }
        .sheet(isPresented: $showLibrary) {
            LibraryPicker { data in
                showLibrary = false
                if let imported = PhotoImportService.makeImportedPhoto(data: data) {
                    handleCapturedPhoto(imported.image)
                }
            } onCancel: {
                showLibrary = false
            }
            .ignoresSafeArea()
        }
        .sheet(isPresented: $showInfoEditor) {
            TicketInfoEditorSheet(title: $title, category: $category, note: $note)
                .environmentObject(theme)
                .onDisappear { userEditedInfo = true }
        }
    }

    /// Ticket stage locked to an explicit size so images can never stretch the layout.
    private func ticketStage(width: CGFloat, height: CGFloat, editableCaption: Bool = false) -> some View {
        FramedTicketStage(
            borderStyle: borderStyle,
            category: category,
            title: title,
            date: date,
            note: editableCaption ? note : "",
            showsEditHint: editableCaption,
            isReadingText: editableCaption && isReadingText
        ) {
            viewfinderContent
        }
        .overlay {
            if editableCaption {
                GeometryReader { geo in
                    let art = borderStyle.frameArt
                    let fitW = min(geo.size.width, geo.size.height * art.aspect)
                    let fitH = fitW / art.aspect
                    let originX = (geo.size.width - fitW) / 2
                    let originY = (geo.size.height - fitH) / 2
                    // Tap area = caption strip under the photo window.
                    Color.clear
                        .contentShape(Rectangle())
                        .frame(width: fitW * 0.94, height: max(fitH * (1 - art.holeBottom), 20))
                        .position(
                            x: originX + fitW * 0.5,
                            y: originY + fitH * (art.holeBottom + (1 - art.holeBottom) / 2)
                        )
                        .onTapGesture { showInfoEditor = true }
                        .accessibilityLabel(L10n.ticketEditInfo)
                        .accessibilityAddTraits(.isButton)
                        .accessibilityIdentifier("ticket.captionEdit")
                }
            }
        }
        // Fit the illustrated frame (fixed PNG aspect) inside the allotted box.
        .frame(width: width, height: height)
        .animation(.spring(response: 0.28, dampingFraction: 0.85), value: borderStyle)
        .onChange(of: borderStyle) { _ in
            refreshAutoRotation()
        }
    }

    /// Tool row under the ticket preview (review state): auto-crop toggle + rotate button.
    private var reviewToolRow: some View {
        HStack(spacing: 10) {
            Spacer(minLength: 0)
            if isCropping {
                HStack(spacing: 6) {
                    ProgressView()
                        .controlSize(.small)
                    Text(L10n.ticketCropping)
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .foregroundStyle(theme.palette.textPrimary)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(Capsule().fill(theme.isCustomPhoto ? theme.palette.frostCardFill : theme.palette.cardBg))
            } else if didDetectBorder {
                Button {
                    useAutoCrop.toggle()
                    refreshAutoRotation()
                    recognizeTicketText()
                } label: {
                    Label(
                        L10n.ticketAutoCrop,
                        systemImage: useAutoCrop ? "checkmark.circle.fill" : "circle"
                    )
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .foregroundStyle(useAutoCrop ? Color.white : theme.palette.textPrimary)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(
                        Capsule().fill(useAutoCrop ? theme.palette.primaryButtonBottom : (theme.isCustomPhoto ? theme.palette.frostCardFill : theme.palette.cardBg))
                    )
                    .overlay(
                        Capsule().stroke(theme.palette.cardBorder.opacity(useAutoCrop ? 0 : 0.8), lineWidth: 1)
                    )
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("ticket.autoCropToggle")
            }

            if !isCropping, basePhoto != nil {
                Button {
                    rotateTicketClockwise()
                } label: {
                    Label(L10n.ticketRotate, systemImage: "rotate.right")
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .foregroundStyle(theme.palette.textPrimary)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(
                            Capsule().fill(theme.isCustomPhoto ? theme.palette.frostCardFill : theme.palette.cardBg)
                        )
                        .overlay(
                            Capsule().stroke(theme.palette.cardBorder.opacity(0.8), lineWidth: 1)
                        )
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("ticket.rotateButton")
            }
            Spacer(minLength: 0)
        }
        .animation(.easeInOut(duration: 0.18), value: isCropping)
    }

    private var topBar: some View {
        HStack {
            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 15, weight: .heavy))
                    .foregroundStyle(theme.palette.textTitle)
                    .frame(width: 38, height: 38)
                    .background(Circle().fill(theme.isCustomPhoto ? theme.palette.frostCardFill : theme.palette.cardBg))
                    .overlay(Circle().stroke(theme.palette.cardBorder.opacity(0.7), lineWidth: 1))
            }
            .buttonStyle(.plain)
            .accessibilityLabel(L10n.commonCancel)

            Spacer()

            Text(L10n.ticketCameraTitle)
                .font(.system(size: 18, weight: .heavy, design: .rounded))
                .foregroundStyle(theme.palette.textTitle)
                .padding(.horizontal, 14)
                .padding(.vertical, 6)
                .background(Capsule().fill(theme.isCustomPhoto ? theme.palette.frostCardFill : theme.palette.cardBg.opacity(0.88)))
                .overlay(Capsule().stroke(theme.palette.cardBorder.opacity(0.6), lineWidth: 1))

            Spacer()

            if showsLiveCamera && camera.canSwitchCamera && camera.status == .running {
                Button {
                    camera.switchCamera()
                } label: {
                    Image(systemName: "arrow.triangle.2.circlepath.camera")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(theme.palette.textTitle)
                        .frame(width: 38, height: 38)
                        .background(Circle().fill(theme.isCustomPhoto ? theme.palette.frostCardFill : theme.palette.cardBg))
                        .overlay(Circle().stroke(theme.palette.cardBorder.opacity(0.7), lineWidth: 1))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(L10n.captureSwitchCamera)
            } else if !showsLiveCamera {
                Button {
                    retakePhoto()
                } label: {
                    Image(systemName: "arrow.counterclockwise")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(theme.palette.textTitle)
                        .frame(width: 38, height: 38)
                        .background(Circle().fill(theme.isCustomPhoto ? theme.palette.frostCardFill : theme.palette.cardBg))
                        .overlay(Circle().stroke(theme.palette.cardBorder.opacity(0.7), lineWidth: 1))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(L10n.captureRetake)
            } else {
                Color.clear.frame(width: 38, height: 38)
            }
        }
    }

    @ViewBuilder
    private var viewfinderContent: some View {
        ZStack {
            if let photo = effectivePhoto {
                // Fixed container + scaledToFit: the whole ticket is always shown at its
                // real aspect ratio (portrait, landscape or square), never zoomed or cropped.
                GeometryReader { geo in
                    ZStack {
                        Color.black.opacity(0.04)
                        // Build 12: fill the landscape photo window completely (no blank bars).
                        Image(uiImage: photo)
                            .resizable()
                            .scaledToFill()
                            .frame(width: geo.size.width, height: geo.size.height)
                            .clipped()
                            .id(rotationQuarterTurns)
                            .transition(.opacity)
                    }
                    .frame(width: geo.size.width, height: geo.size.height)
                    .clipped()
                }
            } else {
                switch camera.status {
                case .running:
                    // Live feed fills the photo window but is locked to the window size.
                    GeometryReader { geo in
                        ZStack {
                            if let live = camera.previewImage {
                                Image(uiImage: live)
                                    .resizable()
                                    .scaledToFill()
                                    .frame(width: geo.size.width, height: geo.size.height)
                            } else {
                                CameraFeedView(session: camera.session)
                                    .frame(width: geo.size.width, height: geo.size.height)
                            }
                        }
                        .frame(width: geo.size.width, height: geo.size.height)
                        .clipped()
                    }
                    TicketCornerBrackets()
                    VStack {
                        Spacer()
                        Text(L10n.ticketAlignHint)
                            .font(.system(size: 11.5, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 5)
                            .background(Capsule().fill(Color.black.opacity(0.45)))
                            .padding(.bottom, 10)
                    }
                case .denied:
                    unavailableView(message: L10n.captureCameraDenied, showSettings: true)
                case .unavailable:
                    unavailableView(message: L10n.captureNoCamera, showSettings: false)
                case .idle:
                    Color(hex: "#2F2924")
                    ProgressView().tint(.white)
                }
            }

        }
    }

    private func unavailableView(message: String, showSettings: Bool) -> some View {
        ZStack {
            Color(hex: "#3A332C")
            VStack(spacing: 10) {
                Image(systemName: "ticket.fill")
                    .font(.system(size: 28, weight: .bold))
                    .foregroundStyle(Color.white.opacity(0.85))
                Text(message)
                    .font(.system(size: 12.5, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 14)
                Button {
                    showLibrary = true
                } label: {
                    Text(L10n.ticketActionLibrary)
                        .font(.system(size: 12, weight: .heavy, design: .rounded))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 7)
                        .background(Capsule().fill(theme.palette.primaryButtonBottom))
                }
                .buttonStyle(.plain)
                if showSettings, let url = URL(string: UIApplication.openSettingsURLString) {
                    Button {
                        UIApplication.shared.open(url)
                    } label: {
                        Text(L10n.captureOpenSettings)
                            .font(.system(size: 11.5, weight: .bold, design: .rounded))
                            .foregroundStyle(Color.white.opacity(0.9))
                            .underline()
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var borderPickerStrip: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack {
                Text(L10n.ticketBorderSection)
                    .font(.system(size: 12.5, weight: .heavy, design: .rounded))
                    .foregroundStyle(theme.palette.textPrimary)
                Spacer()
                Text(L10n.captureKinds(TicketBorderStyle.allCases.count))
                    .font(.system(size: 11.5, weight: .bold, design: .rounded))
                    .foregroundStyle(theme.palette.textSecondary)
            }
            HStack(spacing: 8) {
                ForEach(TicketBorderStyle.allCases) { style in
                    TicketBorderThumbnail(
                        style: style,
                        category: category,
                        selected: borderStyle == style
                    ) {
                        borderStyle = style
                    }
                }
            }
        }
        .padding(11)
        .themedCard(radius: 18)
    }

    private var liveCameraControls: some View {
        HStack {
            Button {
                showLibrary = true
            } label: {
                Image(systemName: "photo.on.rectangle")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(theme.palette.textTitle)
                    .frame(width: 48, height: 48)
                    .background(Circle().fill(theme.isCustomPhoto ? theme.palette.frostCardFill : theme.palette.cardBg))
                    .overlay(Circle().stroke(theme.palette.cardBorder, lineWidth: 1))
            }
            .buttonStyle(.plain)
            .accessibilityLabel(L10n.ticketActionLibrary)

            Spacer()

            Button {
                snapTicketPhoto()
            } label: {
                ZStack {
                    Circle()
                        .fill(
                            LinearGradient(
                                colors: [theme.palette.primaryButtonTop, theme.palette.primaryButtonBottom],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .frame(width: 62, height: 62)
                        .overlay(Circle().stroke(Color.white, lineWidth: 3.5))
                        .shadow(color: theme.palette.primaryButtonShadow.opacity(0.35), radius: 6, y: 3)
                    if camera.isCapturing {
                        ProgressView().tint(.white)
                    } else {
                        Image(systemName: "camera.fill")
                            .font(.system(size: 20, weight: .bold))
                            .foregroundStyle(.white)
                    }
                }
            }
            .buttonStyle(.plain)
            .disabled(camera.isCapturing)
            .accessibilityLabel(L10n.ticketActionCamera)

            Spacer()

            Menu {
                ForEach(TicketCategory.allCases) { item in
                    Button {
                        category = item
                    } label: {
                        Label(
                            L10n.ticketCategory(item),
                            systemImage: category == item ? "checkmark" : categorySymbol(item)
                        )
                    }
                }
            } label: {
                VStack(spacing: 2) {
                    Image(systemName: categorySymbol(category))
                        .font(.system(size: 15, weight: .bold))
                    Text(L10n.ticketCategory(category))
                        .font(.system(size: 9.5, weight: .heavy, design: .rounded))
                        .lineLimit(1)
                }
                .foregroundStyle(theme.palette.textTitle)
                .frame(width: 56, height: 48)
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(theme.isCustomPhoto ? theme.palette.frostCardFill : theme.palette.cardBg)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(theme.palette.cardBorder, lineWidth: 1)
                )
            }
        }
        .padding(.top, 2)
    }

    private var reviewAndSaveControls: some View {
        VStack(spacing: 9) {
            HStack(spacing: 10) {
                Button {
                    retakePhoto()
                } label: {
                    Label(L10n.captureRetake, systemImage: "arrow.counterclockwise")
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                        .foregroundStyle(theme.palette.textTitle)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 13)
                        .background(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .fill(theme.isCustomPhoto ? theme.palette.frostCardFill : theme.palette.cardBg)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .stroke(theme.palette.cardBorder, lineWidth: 1.2)
                        )
                }
                .buttonStyle(.plain)

                Button {
                    saveTicket()
                } label: {
                    Label(L10n.ticketSaveToFolder, systemImage: "checkmark.circle.fill")
                        .font(.system(size: 14, weight: .heavy, design: .rounded))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 13)
                        .background(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .fill(
                                    LinearGradient(
                                        colors: [theme.palette.primaryButtonTop, theme.palette.primaryButtonBottom],
                                        startPoint: .top,
                                        endPoint: .bottom
                                    )
                                )
                                .shadow(color: theme.palette.primaryButtonShadow.opacity(0.35), radius: 5, y: 3)
                        )
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func categorySymbol(_ category: TicketCategory) -> String {
        switch category {
        case .train: return "tram.fill"
        case .shrine: return "building.columns.fill"
        case .cafe: return "cup.and.saucer.fill"
        case .other: return "ticket.fill"
        }
    }

    private func snapTicketPhoto() {
        guard camera.status == .running else {
            if camera.status == .idle { camera.start() }
            return
        }
        camera.capturePhoto { image in
            guard let image else { return }
            let clean = PhotoImportService.downscaled(image, maxDimension: 2000)
            handleCapturedPhoto(clean)
        }
    }

    private func retakePhoto() {
        originalPhoto = nil
        croppedPhoto = nil
        didDetectBorder = false
        useAutoCrop = true
        isCropping = false
        rotationQuarterTurns = 0
        userAdjustedRotation = false
        title = ""
        note = ""
        isReadingText = false
        userEditedInfo = false
        textReadToken += 1
    }

    /// Reads the ticket text (on-device Vision OCR) from the photo as it is shown, and
    /// fills category / title / short note unless the user already edited them.
    private func recognizeTicketText() {
        guard let photo = effectivePhoto else { return }
        textReadToken += 1
        let token = textReadToken
        isReadingText = true
        Task {
            let suggestion = await TicketTextRecognizer.recognize(photo)
            await MainActor.run {
                guard token == textReadToken else { return }
                isReadingText = false
                guard let suggestion, !userEditedInfo else { return }
                if let category = suggestion.category { self.category = category }
                if let title = suggestion.title { self.title = title }
                if let note = suggestion.note { self.note = note }
            }
        }
    }

    private func handleCapturedPhoto(_ image: UIImage) {
        originalPhoto = image
        croppedPhoto = nil
        didDetectBorder = false
        useAutoCrop = true
        isCropping = true
        rotationQuarterTurns = 0
        userAdjustedRotation = false
        refreshAutoRotation()

        Task {
            let result = await TicketCropper.detectAndCrop(image)
            await MainActor.run {
                isCropping = false
                if result.didCrop {
                    croppedPhoto = result.image
                    didDetectBorder = true
                    useAutoCrop = true
                } else {
                    croppedPhoto = nil
                    didDetectBorder = false
                    useAutoCrop = false
                }
                refreshAutoRotation()
                recognizeTicketText()
            }
        }
    }

    private func saveTicket() {
        let trimmedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let stub = TicketStub(
            id: UUID(),
            title: trimmedTitle.isEmpty ? L10n.ticketCategory(category) : trimmedTitle,
            subtitle: "",
            category: category,
            date: date,
            prefectureCode: nil,
            amountJPY: nil,
            note: note.trimmingCharacters(in: .whitespacesAndNewlines),
            photoRelativePath: nil,
            linkedEntryID: nil,
            iconAssetName: nil,
            isDemo: false,
            borderStyle: borderStyle
        )
        try? store.addTicket(stub, photo: effectivePhoto)
        dismiss()
    }
}

// MARK: - Ticket Folder List

struct TicketFolderView: View {
    /// When shown directly as a bottom-tab root, there is nothing to go back to.
    var isRootTab: Bool = false

    private enum TicketSheet: String, Identifiable {
        case detail
        case editor
        case library
        var id: String { rawValue }
    }

    private struct CameraLaunch: Identifiable {
        let id = UUID()
        let initialPhoto: UIImage?
    }

    @EnvironmentObject private var store: LocalStore
    @EnvironmentObject private var theme: ThemeManager
    @EnvironmentObject private var language: AppLanguage
    @State private var filter: TicketCategory?
    @State private var activeSheet: TicketSheet?
    @State private var cameraLaunch: CameraLaunch?
    @State private var viewing: TicketStub?
    @State private var editing: TicketStub?

    private var visible: [TicketStub] {
        store.tickets.filter { filter == nil || $0.category == filter }
    }

    private static let tiltAngles: [Double] = [-1.4, 1.2, -0.9, 1.3]

    var body: some View {
        ZStack {
            AppCanvas()
                .allowsHitTesting(false)
            ScrollView {
                VStack(spacing: 14) {
                    ScreenHeader(title: L10n.ticketTitle, showsBack: !isRootTab)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            filterChip(nil, L10n.ticketAll + " (\(store.tickets.count))")
                            ForEach(TicketCategory.allCases) { category in
                                filterChip(category, L10n.ticketCategory(category))
                            }
                        }
                    }
                    VStack(alignment: .leading, spacing: 12) {
                        HStack(spacing: 8) {
                            Image(systemName: "ticket.fill")
                                .font(.system(size: 15, weight: .bold))
                                .foregroundStyle(theme.palette.primaryButtonBottom)
                            Text(L10n.ticketCapture)
                                .font(.system(size: 13, weight: .bold, design: .rounded))
                                .foregroundStyle(theme.palette.textPrimary)
                                .lineLimit(2)
                        }
                        HStack(spacing: 10) {
                            Button {
                                cameraLaunch = CameraLaunch(initialPhoto: nil)
                            } label: {
                                Label(L10n.ticketActionCamera, systemImage: "camera.fill")
                                    .font(.system(size: 14, weight: .heavy, design: .rounded))
                                    .foregroundStyle(.white)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 13)
                                    .background(
                                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                                            .fill(
                                                LinearGradient(
                                                    colors: [theme.palette.primaryButtonTop, theme.palette.primaryButtonBottom],
                                                    startPoint: .top,
                                                    endPoint: .bottom
                                                )
                                            )
                                            .shadow(color: theme.palette.primaryButtonShadow.opacity(0.32), radius: 5, y: 3)
                                    )
                                    .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                            }
                            .buttonStyle(.plain)

                            Button {
                                activeSheet = .library
                            } label: {
                                Label(L10n.ticketActionLibrary, systemImage: "photo.on.rectangle")
                                    .font(.system(size: 14, weight: .heavy, design: .rounded))
                                    .foregroundStyle(theme.palette.textTitle)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 13)
                                    .background(
                                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                                            .fill(theme.palette.cardBgSecondary)
                                    )
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                                            .stroke(theme.palette.primaryButtonBottom.opacity(0.45), lineWidth: 1.4)
                                    )
                                    .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(14)
                    .themedCard(radius: 18)

                    if visible.isEmpty {
                        VStack(spacing: 10) {
                            CatAvatarView(size: 64)
                            Text(L10n.ticketEmpty)
                                .font(.system(size: 14, weight: .bold, design: .rounded))
                                .foregroundStyle(theme.palette.textSecondary)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(30)
                        .themedCard(radius: 20)
                    } else {
                        ForEach(Array(visible.enumerated()), id: \.element.id) { index, ticket in
                            Button {
                                viewing = ticket
                                activeSheet = .detail
                            } label: {
                                DecorativeTicketCard(
                                    ticket: ticket,
                                    photo: store.image(relativePath: ticket.photoRelativePath),
                                    tiltDegrees: Self.tiltAngles[index % Self.tiltAngles.count],
                                    isDetail: false
                                )
                            }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("ticket.card.\(index)")
                            .contextMenu {
                                Button(L10n.ticketEdit) {
                                    editing = ticket
                                    activeSheet = .editor
                                }
                                Button(L10n.commonDelete, role: .destructive) {
                                    try? store.deleteTicket(id: ticket.id)
                                }
                            }
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 10)
                .padding(.bottom, 30)
            }
        }
        .sheet(item: $activeSheet) { sheet in
            Group {
                switch sheet {
                case .detail:
                    if let current = viewing.flatMap({ v in store.tickets.first(where: { $0.id == v.id }) ?? v }) {
                        TicketDetailSheet(
                            ticket: current,
                            onEdit: { target in
                                activeSheet = nil
                                editing = target
                                DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                                    activeSheet = .editor
                                }
                            }
                        )
                    }
                case .editor:
                    TicketEditorView(existing: editing, initialPhoto: nil)
                case .library:
                    LibraryPicker { data in
                        activeSheet = nil
                        if let photo = PhotoImportService.makeImportedPhoto(data: data) {
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                                cameraLaunch = CameraLaunch(initialPhoto: photo.image)
                            }
                        }
                    } onCancel: {
                        activeSheet = nil
                    }
                    .ignoresSafeArea()
                }
            }
            .environmentObject(store)
            .environmentObject(theme)
            .environmentObject(language)
        }
        .fullScreenCover(item: $cameraLaunch) { launch in
            TicketCameraCaptureView(initialPhoto: launch.initialPhoto)
                .environmentObject(store)
                .environmentObject(theme)
                .environmentObject(language)
        }
    }

    private func filterChip(_ category: TicketCategory?, _ title: String) -> some View {
        let on = filter == category
        return Button {
            filter = category
        } label: {
            Text(title)
                .font(.system(size: 12, weight: .bold, design: .rounded))
                .foregroundStyle(on ? Color.white : theme.palette.textPrimary)
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(Capsule().fill(on ? theme.palette.primaryButtonBottom : theme.palette.cardBg))
                .overlay(Capsule().stroke(theme.palette.cardBorder, lineWidth: on ? 0 : 1))
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Ticket Detail Sheet (Straight, Crisp View)

struct TicketDetailSheet: View {
    @EnvironmentObject private var store: LocalStore
    @EnvironmentObject private var theme: ThemeManager
    @Environment(\.dismiss) private var dismiss
    var ticket: TicketStub
    var onEdit: (TicketStub) -> Void

    var body: some View {
        NavigationStack {
            ZStack {
                AppCanvas()
                    .allowsHitTesting(false)
                ScrollView {
                    VStack(spacing: 16) {
                        DecorativeTicketCard(
                            ticket: ticket,
                            photo: store.image(relativePath: ticket.photoRelativePath),
                            tiltDegrees: 0,
                            isDetail: true
                        )
                        if !ticket.note.isEmpty {
                            VStack(alignment: .leading, spacing: 6) {
                                Text(L10n.editorNotes)
                                    .font(.system(size: 12, weight: .bold, design: .rounded))
                                    .foregroundStyle(theme.palette.textSecondary)
                                Text(ticket.note)
                                    .font(.system(size: 14, weight: .medium, design: .rounded))
                                    .foregroundStyle(theme.palette.textPrimary)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }
                            .padding(14)
                            .themedCard(radius: 16)
                        }
                    }
                    .padding(.horizontal, 18)
                    .padding(.top, 12)
                    .padding(.bottom, 28)
                }
            }
            .navigationTitle(L10n.ticketDetailTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L10n.commonCancel) { dismiss() }
                }
                ToolbarItem(placement: .primaryAction) {
                    Button(L10n.ticketEdit) { onEdit(ticket) }
                }
            }
        }
    }
}

// MARK: - Ticket Editor with Auto-Crop & Border Style Picker

struct TicketEditorView: View {
    private enum EditorPhotoSheet: String, Identifiable {
        case library
        case camera
        var id: String { rawValue }
    }

    @EnvironmentObject private var store: LocalStore
    @EnvironmentObject private var theme: ThemeManager
    @Environment(\.dismiss) private var dismiss
    var existing: TicketStub?
    var initialPhoto: UIImage?

    @State private var title = ""
    @State private var subtitle = ""
    @State private var category: TicketCategory = .train
    @State private var borderStyle: TicketBorderStyle = .vintageRail
    @State private var date = Date()
    @State private var prefectureCode = ""
    @State private var amount = ""
    @State private var note = ""

    @State private var originalPhoto: UIImage?
    @State private var croppedPhoto: UIImage?
    @State private var useAutoCrop = true
    @State private var didDetectBorder = false
    @State private var isCropping = false
    @State private var cropStatusMessage: String?
    @State private var photoSheet: EditorPhotoSheet?
    @State private var hasLoaded = false
    @State private var rotationQuarterTurns = 0
    @State private var userAdjustedRotation = false
    /// True when editing a ticket that was already saved: keep its stored direction.
    @State private var keepsSavedDirection = false

    private var basePhoto: UIImage? {
        if useAutoCrop, let croppedPhoto {
            return croppedPhoto
        }
        return originalPhoto
    }

    private var effectivePhoto: UIImage? {
        guard let base = basePhoto else { return nil }
        let turns = ((rotationQuarterTurns % 4) + 4) % 4
        if turns == 0 { return base }
        return base.rotatedClockwise(quarterTurns: turns)
    }

    private func refreshAutoRotation() {
        guard !userAdjustedRotation, !keepsSavedDirection else { return }
        guard let base = basePhoto else {
            rotationQuarterTurns = 0
            return
        }
        withAnimation(.spring(response: 0.32, dampingFraction: 0.85)) {
            rotationQuarterTurns = TicketPhotoFit.autoQuarterTurns(for: base, style: borderStyle)
        }
    }

    private func rotateTicketClockwise() {
        userAdjustedRotation = true
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        withAnimation(.spring(response: 0.32, dampingFraction: 0.82)) {
            rotationQuarterTurns = (rotationQuarterTurns + 1) % 4
        }
    }

    private var previewStub: TicketStub {
        TicketStub(
            id: existing?.id ?? UUID(),
            title: title.isEmpty ? L10n.ticketCategory(category) : title,
            subtitle: subtitle,
            category: category,
            date: date,
            prefectureCode: prefectureCode.isEmpty ? nil : prefectureCode,
            amountJPY: Int(amount),
            note: note,
            photoRelativePath: existing?.photoRelativePath,
            linkedEntryID: existing?.linkedEntryID,
            iconAssetName: existing?.iconAssetName,
            isDemo: false,
            borderStyle: borderStyle
        )
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack(spacing: 12) {
                        if UIImagePickerController.isSourceTypeAvailable(.camera) {
                            Button {
                                photoSheet = .camera
                            } label: {
                                Label(L10n.ticketCamera, systemImage: "camera.fill")
                                    .font(.system(size: 13, weight: .bold, design: .rounded))
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(theme.palette.primaryButtonBottom)
                        }
                        Button {
                            photoSheet = .library
                        } label: {
                            Label(L10n.captureLibrary, systemImage: "photo.on.rectangle")
                                .font(.system(size: 13, weight: .bold, design: .rounded))
                        }
                        .buttonStyle(.bordered)
                    }

                    if isCropping {
                        HStack(spacing: 8) {
                            ProgressView()
                            Text(L10n.ticketCropping)
                                .font(.system(size: 12, weight: .medium, design: .rounded))
                                .foregroundStyle(.secondary)
                        }
                    }

                    if didDetectBorder {
                        Toggle(L10n.ticketAutoCrop, isOn: $useAutoCrop)
                            .onChange(of: useAutoCrop) { _ in
                                refreshAutoRotation()
                            }
                    }

                    if let cropStatusMessage {
                        Text(cropStatusMessage)
                            .font(.system(size: 12, weight: .medium, design: .rounded))
                            .foregroundStyle(.secondary)
                    }

                    if let effectivePhoto {
                        DecorativeTicketCard(
                            ticket: previewStub,
                            photo: effectivePhoto,
                            tiltDegrees: 0,
                            isDetail: false,
                            usesSkinStationery: false
                        )
                        .listRowInsets(EdgeInsets(top: 10, leading: 10, bottom: 6, trailing: 10))
                        .listRowBackground(Color.clear)

                        HStack {
                            Spacer(minLength: 0)
                            Button {
                                rotateTicketClockwise()
                            } label: {
                                Label(L10n.ticketRotate, systemImage: "rotate.right")
                                    .font(.system(size: 13, weight: .bold, design: .rounded))
                            }
                            .buttonStyle(.bordered)
                            .tint(theme.palette.primaryButtonBottom)
                            .disabled(isCropping)
                            .accessibilityIdentifier("ticket.editorRotateButton")
                            Spacer(minLength: 0)
                        }
                        .listRowBackground(Color.clear)
                    }
                }

                Section(L10n.ticketBorderSection) {
                    HStack(spacing: 8) {
                        ForEach(TicketBorderStyle.allCases) { style in
                            TicketBorderThumbnail(
                                style: style,
                                category: category,
                                selected: borderStyle == style
                            ) {
                                borderStyle = style
                            }
                        }
                    }
                    .padding(.vertical, 4)
                }

                Section {
                    TextField(L10n.ticketTitlePlaceholder, text: $title)
                    TextField(L10n.editorNotes, text: $subtitle)
                    Picker(L10n.ticketAll, selection: $category) {
                        ForEach(TicketCategory.allCases) { item in
                            Text(L10n.ticketCategory(item)).tag(item)
                        }
                    }
                    DatePicker(L10n.editorDate, selection: $date, displayedComponents: .date)
                    Picker(L10n.editorPrefecture, selection: $prefectureCode) {
                        Text("—").tag("")
                        ForEach(PrefectureCatalog.all) { prefecture in
                            Text(prefecture.localizedName).tag(prefecture.code)
                        }
                    }
                    TextField(L10n.editorCost, text: $amount)
                        .keyboardType(.numberPad)
                    TextField(L10n.ticketNotePlaceholder, text: $note)
                }
            }
            .navigationTitle(existing == nil ? L10n.ticketAdd : L10n.ticketEdit)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L10n.commonCancel) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(L10n.commonSave) { save() }
                }
            }
            .onAppear(perform: load)
            .sheet(item: $photoSheet) { sheet in
                switch sheet {
                case .library:
                    LibraryPicker { data in
                        photoSheet = nil
                        if let imported = PhotoImportService.makeImportedPhoto(data: data) {
                            handleNewPhoto(imported.image)
                        }
                    } onCancel: {
                        photoSheet = nil
                    }
                    .ignoresSafeArea()
                case .camera:
                    CameraPicker { image, _ in
                        photoSheet = nil
                        let normalized = PhotoImportService.downscaled(PhotoImportService.upright(image), maxDimension: 2000)
                        handleNewPhoto(normalized)
                    } onCancel: {
                        photoSheet = nil
                    }
                    .ignoresSafeArea()
                }
            }
        }
    }

    private func load() {
        guard !hasLoaded else { return }
        hasLoaded = true
        if let existing {
            title = existing.title
            subtitle = existing.subtitle
            category = existing.category
            borderStyle = existing.resolvedBorderStyle
            date = existing.date
            prefectureCode = existing.prefectureCode ?? ""
            amount = existing.amountJPY.map(String.init) ?? ""
            note = existing.note
            if let saved = store.image(relativePath: existing.photoRelativePath) {
                originalPhoto = saved
                keepsSavedDirection = true
                rotationQuarterTurns = 0
                userAdjustedRotation = false
                return
            }
        }
        if let initialPhoto {
            handleNewPhoto(initialPhoto)
        }
    }

    private func handleNewPhoto(_ image: UIImage) {
        originalPhoto = image
        croppedPhoto = nil
        didDetectBorder = false
        useAutoCrop = true
        cropStatusMessage = nil
        isCropping = true
        keepsSavedDirection = false
        rotationQuarterTurns = 0
        userAdjustedRotation = false
        refreshAutoRotation()

        Task {
            let result = await TicketCropper.detectAndCrop(image)
            await MainActor.run {
                isCropping = false
                if result.didCrop {
                    croppedPhoto = result.image
                    didDetectBorder = true
                    useAutoCrop = true
                    cropStatusMessage = L10n.ticketCropApplied
                } else {
                    croppedPhoto = nil
                    didDetectBorder = false
                    useAutoCrop = false
                    cropStatusMessage = L10n.ticketCropNotFound
                }
                refreshAutoRotation()
            }
        }
    }

    private func save() {
        try? store.addTicket(previewStub, photo: effectivePhoto)
        dismiss()
    }
}
