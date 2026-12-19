import SwiftUI
import UIKit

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
        p.addLine(to: CGPoint(x: rect.maxX, y: ny - nr))
        p.addArc(
            center: CGPoint(x: rect.maxX, y: ny),
            radius: nr,
            startAngle: .degrees(-90),
            endAngle: .degrees(90),
            clockwise: true
        )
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
        p.addLine(to: CGPoint(x: rect.minX, y: ny + nr))
        p.addArc(
            center: CGPoint(x: rect.minX, y: ny),
            radius: nr,
            startAngle: .degrees(90),
            endAngle: .degrees(-90),
            clockwise: true
        )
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
    var angle: Double = -3.5

    var body: some View {
        ZStack {
            Rectangle()
                .fill(tint.opacity(0.45))
            Canvas { context, size in
                let step: CGFloat = 8
                var x: CGFloat = -size.height
                while x < size.width + size.height {
                    var line = Path()
                    line.move(to: CGPoint(x: x, y: size.height))
                    line.addLine(to: CGPoint(x: x + size.height, y: 0))
                    context.stroke(line, with: .color(.white.opacity(0.38)), lineWidth: 2)
                    x += step
                }
            }
        }
        .frame(width: 78, height: 18)
        .overlay(
            Rectangle()
                .stroke(Color.white.opacity(0.42), lineWidth: 0.7)
        )
        .shadow(color: Color.black.opacity(0.08), radius: 2, y: 1)
        .rotationEffect(.degrees(angle))
        .allowsHitTesting(false)
    }
}

struct TicketCornerStamp: View {
    var date: Date
    var tint: Color

    private var shortDate: String {
        let f = DateFormatter()
        f.dateFormat = "MM.dd"
        return f.string(from: date)
    }

    var body: some View {
        ZStack {
            Circle()
                .stroke(tint.opacity(0.68), lineWidth: 1.5)
            Circle()
                .stroke(tint.opacity(0.45), style: StrokeStyle(lineWidth: 0.9, dash: [2.5, 2]))
                .padding(3)
            VStack(spacing: 1) {
                Text(L10n.ticketStampLabel)
                    .font(.system(size: 8, weight: .heavy, design: .rounded))
                    .foregroundStyle(tint.opacity(0.82))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Text(shortDate)
                    .font(.system(size: 7.5, weight: .bold, design: .monospaced))
                    .foregroundStyle(tint.opacity(0.78))
            }
            .padding(.horizontal, 4)
        }
        .frame(width: 42, height: 42)
        .rotationEffect(.degrees(-12))
        .allowsHitTesting(false)
    }
}

struct DecorativeTicketCard: View {
    @EnvironmentObject private var theme: ThemeManager
    var ticket: TicketStub
    var photo: UIImage?
    var tiltDegrees: Double = 0
    var isDetail: Bool = false

    private var hasPhoto: Bool { photo != nil }
    private var notchRatio: CGFloat { hasPhoto ? (isDetail ? 0.72 : 0.66) : 0.5 }

    private var tapeTint: Color {
        switch ticket.category {
        case .train: return theme.palette.accentGold
        case .shrine: return theme.palette.accentPink
        case .cafe: return theme.palette.accentGreen
        case .other: return theme.palette.primaryButtonBottom
        }
    }

    private var stampTint: Color {
        switch ticket.category {
        case .train: return Color(hex: "#C85A5A")
        case .shrine: return Color(hex: "#D65B7A")
        case .cafe: return Color(hex: "#5E8C6A")
        case .other: return Color(hex: "#B57B4C")
        }
    }

    private var paperFill: Color {
        if theme.isCustomPhoto {
            return Color.white.opacity(0.86)
        }
        if theme.palette.isDark {
            return theme.palette.cardBg
        }
        return Color(hex: "#FFFDF7")
    }

    var body: some View {
        let shape = TicketStubShape(cornerRadius: 16, notchRadius: 9, notchRatio: notchRatio)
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
                            .frame(maxHeight: isDetail ? 360 : 176)
                            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                            .padding(6)
                    }
                    .padding(.horizontal, 14)
                    .padding(.top, 16)
                    .padding(.bottom, 10)

                    perforationLine
                        .padding(.horizontal, 14)

                    HStack(alignment: .center, spacing: 10) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(categoryHeader)
                                .font(.system(size: 9, weight: .heavy, design: .rounded))
                                .foregroundStyle(theme.palette.textSecondary)
                                .lineLimit(1)
                            Text(ticket.title.isEmpty ? L10n.homeTickets : ticket.title)
                                .font(.system(size: isDetail ? 18 : 15, weight: .heavy, design: .rounded))
                                .foregroundStyle(theme.palette.textPrimary)
                                .lineLimit(isDetail ? 2 : 1)
                            Text(detailLine)
                                .font(.system(size: 11, weight: .medium, design: .rounded))
                                .foregroundStyle(theme.palette.textSecondary)
                                .lineLimit(1)
                        }
                        Spacer(minLength: 6)
                        TicketCornerStamp(date: ticket.date, tint: stampTint)
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 10)
                    .padding(.bottom, 14)
                } else {
                    HStack(spacing: 10) {
                        StickerGlyph(name: ticket.iconAssetName ?? StickerCatalog.pinkStamp)
                            .frame(width: 44, height: 44)
                            .padding(6)
                            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(tapeTint.opacity(0.16)))
                        VStack(alignment: .leading, spacing: 3) {
                            Text(categoryHeader)
                                .font(.system(size: 9, weight: .heavy, design: .rounded))
                                .foregroundStyle(theme.palette.textSecondary)
                                .lineLimit(1)
                            Text(ticket.title.isEmpty ? L10n.homeTickets : ticket.title)
                                .font(.system(size: isDetail ? 18 : 15, weight: .heavy, design: .rounded))
                                .foregroundStyle(theme.palette.textPrimary)
                                .lineLimit(isDetail ? 2 : 1)
                            Text(detailLine)
                                .font(.system(size: 11, weight: .medium, design: .rounded))
                                .foregroundStyle(theme.palette.textSecondary)
                                .lineLimit(1)
                        }
                        Spacer(minLength: 4)
                        verticalPerforation
                            .frame(width: 1, height: 48)
                            .padding(.horizontal, 2)
                        TicketCornerStamp(date: ticket.date, tint: stampTint)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 16)
                }
            }
            .background(shape.fill(paperFill))
            .overlay(shape.stroke(theme.palette.cardBorder.opacity(0.9), lineWidth: 1.3))
            .overlay(
                shape
                    .inset(by: 4)
                    .stroke(theme.palette.cardBorder.opacity(0.32), lineWidth: 0.8)
            )
            .clipShape(shape)
            .shadow(color: Color.black.opacity(0.13), radius: 8, x: 0, y: 4)
            .padding(.top, 10)

            WashiTapeStrip(tint: tapeTint, angle: tiltDegrees >= 0 ? -3.2 : 3.2)
                .offset(y: 1)
        }
        .rotationEffect(.degrees(tiltDegrees))
    }

    private var perforationLine: some View {
        GeometryReader { geo in
            Path { path in
                path.move(to: CGPoint(x: 0, y: 0.5))
                path.addLine(to: CGPoint(x: geo.size.width, y: 0.5))
            }
            .stroke(
                theme.palette.cardBorder.opacity(0.7),
                style: StrokeStyle(lineWidth: 1.1, dash: [5, 4])
            )
        }
        .frame(height: 1)
    }

    private var verticalPerforation: some View {
        GeometryReader { geo in
            Path { path in
                path.move(to: CGPoint(x: 0.5, y: 0))
                path.addLine(to: CGPoint(x: 0.5, y: geo.size.height))
            }
            .stroke(
                theme.palette.cardBorder.opacity(0.65),
                style: StrokeStyle(lineWidth: 1.1, dash: [4, 3])
            )
        }
    }

    private var categoryHeader: String {
        if ticket.category == .train && ticket.subtitle.isEmpty {
            return "RAILWAY TICKET"
        }
        return ticket.subtitle.isEmpty ? L10n.ticketCategory(ticket.category) : ticket.subtitle
    }

    private var detailLine: String {
        var parts = [EXIFDate.dayString(ticket.date)]
        if let code = ticket.prefectureCode, let pref = PrefectureCatalog.prefecture(code: code) {
            parts.append(pref.shortName)
        }
        if let amount = ticket.amountJPY { parts.append("¥\(amount)") }
        return parts.joined(separator: " · ")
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
        case camera
        var id: String { rawValue }
    }

    @EnvironmentObject private var store: LocalStore
    @EnvironmentObject private var theme: ThemeManager
    @EnvironmentObject private var language: AppLanguage
    @State private var filter: TicketCategory?
    @State private var activeSheet: TicketSheet?
    @State private var viewing: TicketStub?
    @State private var editing: TicketStub?
    @State private var pendingPhoto: UIImage?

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
                                if UIImagePickerController.isSourceTypeAvailable(.camera) {
                                    activeSheet = .camera
                                } else {
                                    activeSheet = .library
                                }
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
                            .accessibilityIdentifier("ticket.action.camera")

                            Button {
                                activeSheet = .library
                            } label: {
                                Label(L10n.ticketActionLibrary, systemImage: "photo.on.rectangle.angled")
                                    .font(.system(size: 14, weight: .heavy, design: .rounded))
                                    .foregroundStyle(theme.palette.primaryButtonBottom)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 13)
                                    .background(
                                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                                            .fill(Color.white.opacity(theme.palette.isDark ? 0.14 : 0.94))
                                    )
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                                            .stroke(theme.palette.primaryButtonBottom.opacity(0.75), lineWidth: 1.6)
                                    )
                                    .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                            }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("ticket.action.library")
                        }
                    }
                    .padding(14)
                    .themedCard(radius: 18)
                    ForEach(Array(visible.enumerated()), id: \.element.id) { index, ticket in
                        let angle = Self.tiltAngles[index % Self.tiltAngles.count]
                        let photo = store.image(relativePath: ticket.photoRelativePath)
                        Button {
                            viewing = ticket
                            activeSheet = .detail
                        } label: {
                            DecorativeTicketCard(
                                ticket: ticket,
                                photo: photo,
                                tiltDegrees: angle,
                                isDetail: false
                            )
                        }
                        .buttonStyle(.plain)
                        .padding(.vertical, 2)
                    }

                    if visible.isEmpty {
                        Text(L10n.ticketEmpty)
                            .foregroundStyle(theme.palette.textSecondary)
                    }
                }
                .padding(.horizontal, 18)
                .padding(.top, 8)
                .padding(.bottom, 24)
            }
        }
        .navigationBarHidden(true)
        .toolbarBackground(.hidden, for: .navigationBar)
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
                                pendingPhoto = nil
                                DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                                    activeSheet = .editor
                                }
                            }
                        )
                    }
                case .editor:
                    TicketEditorView(existing: editing, initialPhoto: pendingPhoto)
                case .library:
                    LibraryPicker { data in
                        activeSheet = nil
                        if let photo = PhotoImportService.makeImportedPhoto(data: data) {
                            startTicket(photo: photo.image)
                        }
                    } onCancel: {
                        activeSheet = nil
                    }
                    .ignoresSafeArea()
                case .camera:
                    CameraPicker { image, _ in
                        activeSheet = nil
                        startTicket(photo: PhotoImportService.downscaled(PhotoImportService.upright(image), maxDimension: 2000))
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
    }

    private func startTicket(photo: UIImage) {
        editing = TicketStub(
            id: UUID(),
            title: "",
            subtitle: "",
            category: .other,
            date: Date(),
            prefectureCode: nil,
            amountJPY: nil,
            note: "",
            photoRelativePath: nil,
            linkedEntryID: nil,
            iconAssetName: nil,
            isDemo: false
        )
        pendingPhoto = photo
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
            activeSheet = .editor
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

// MARK: - Ticket Editor with Auto-Crop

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
    @State private var date = Date()
    @State private var prefectureCode = ""
    @State private var amount = ""
    @State private var note = ""

    @State private var originalPhoto: UIImage?
    @State private var croppedPhoto: UIImage?
    @State private var didDetectBorder = false
    @State private var useAutoCrop = true
    @State private var isCropping = false
    @State private var cropStatusMessage: String?
    @State private var photoSheet: EditorPhotoSheet?
    @State private var hasLoaded = false

    private var effectivePhoto: UIImage? {
        if useAutoCrop, didDetectBorder, let croppedPhoto {
            return croppedPhoto
        }
        return originalPhoto
    }

    private var previewStub: TicketStub {
        TicketStub(
            id: existing?.id ?? UUID(),
            title: title.isEmpty ? L10n.homeTickets : title,
            subtitle: subtitle,
            category: category,
            date: date,
            prefectureCode: prefectureCode.isEmpty ? nil : prefectureCode,
            amountJPY: Int(amount.filter(\.isNumber)),
            note: note,
            photoRelativePath: existing?.photoRelativePath,
            linkedEntryID: existing?.linkedEntryID,
            iconAssetName: existing?.iconAssetName,
            isDemo: existing?.isDemo ?? false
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
                                Label(L10n.ticketCamera, systemImage: "camera")
                            }
                            .buttonStyle(.bordered)
                        }
                        Button {
                            photoSheet = .library
                        } label: {
                            Label(L10n.captureLibrary, systemImage: "photo.on.rectangle")
                        }
                        .buttonStyle(.bordered)
                    }

                    if isCropping {
                        HStack(spacing: 10) {
                            ProgressView()
                            Text(L10n.ticketCropping)
                                .font(.system(size: 13, weight: .medium, design: .rounded))
                                .foregroundStyle(.secondary)
                        }
                    }

                    if didDetectBorder {
                        Toggle(L10n.ticketAutoCrop, isOn: $useAutoCrop)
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
                            isDetail: false
                        )
                        .listRowInsets(EdgeInsets(top: 10, leading: 10, bottom: 14, trailing: 10))
                        .listRowBackground(Color.clear)
                    }
                }

                Section {
                    TextField(L10n.ticketTitle, text: $title)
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
                    TextField(L10n.editorNotes, text: $note)
                }
            }
            .navigationTitle(L10n.ticketAdd)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L10n.commonCancel) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(L10n.commonSave) { save() }
                        .disabled(isCropping)
                }
                if existing != nil, store.tickets.contains(where: { $0.id == existing?.id }) {
                    ToolbarItem(placement: .bottomBar) {
                        Button(L10n.commonDelete, role: .destructive) {
                            if let existing { store.deleteTicket(id: existing.id) }
                            dismiss()
                        }
                    }
                }
            }
            .onAppear(perform: load)
            .sheet(item: $photoSheet) { sheet in
                switch sheet {
                case .library:
                    LibraryPicker { data in
                        photoSheet = nil
                        if let imported = PhotoImportService.makeImportedPhoto(data: data)?.image {
                            handleNewPhoto(imported)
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
            date = existing.date
            prefectureCode = existing.prefectureCode ?? ""
            amount = existing.amountJPY.map(String.init) ?? ""
            note = existing.note
            if let saved = store.image(relativePath: existing.photoRelativePath) {
                originalPhoto = saved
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
            }
        }
    }

    private func save() {
        try? store.addTicket(previewStub, photo: effectivePhoto)
        dismiss()
    }
}
