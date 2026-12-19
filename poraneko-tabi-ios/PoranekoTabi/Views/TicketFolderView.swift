import SwiftUI
import UIKit

struct TicketFolderView: View {
    /// When shown directly as a bottom-tab root, there is nothing to go back to.
    var isRootTab: Bool = false
    private enum TicketSheet: String, Identifiable {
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
    @State private var editing: TicketStub?

    private var visible: [TicketStub] {
        store.tickets.filter { filter == nil || $0.category == filter }
    }

    var body: some View {
        ZStack {
        AppCanvas()
        ScrollView {
            VStack(spacing: 12) {
                ScreenHeader(title: L10n.ticketTitle, showsBack: !isRootTab, trailing: L10n.ticketAdd) {
                    editing = nil
                    pendingPhoto = nil
                    activeSheet = .editor
                }
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        filterChip(nil, L10n.ticketAll + " (\(store.tickets.count))")
                        ForEach(TicketCategory.allCases) { category in
                            filterChip(category, L10n.ticketCategory(category))
                        }
                    }
                }
                ForEach(visible) { ticket in
                    Button {
                        editing = ticket
                        pendingPhoto = nil
                        activeSheet = .editor
                    } label: {
                        ticketRow(ticket)
                    }
                    .buttonStyle(.plain)
                }
                Button {
                    if UIImagePickerController.isSourceTypeAvailable(.camera) {
                        activeSheet = .camera
                    } else {
                        activeSheet = .library
                    }
                } label: {
                    Label(L10n.ticketCapture, systemImage: "camera")
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                        .foregroundStyle(theme.palette.textTitle)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .overlay(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .stroke(theme.palette.cardBorder, style: StrokeStyle(lineWidth: 1.4, dash: [6, 4]))
                        )
                }
                .buttonStyle(.plain)
                if visible.isEmpty {
                    Text(L10n.ticketEmpty)
                        .foregroundStyle(theme.palette.textSecondary)
                }
            }
            .padding(.horizontal, 18)
            .padding(.top, 8)
        }
        }
        .navigationBarHidden(true)
        .toolbarBackground(.hidden, for: .navigationBar)
        .sheet(item: $activeSheet) { sheet in
            Group {
                switch sheet {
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

    @State private var pendingPhoto: UIImage?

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

    private func ticketRow(_ ticket: TicketStub) -> some View {
        let tint = rowTint(ticket.category)
        return HStack(spacing: 10) {
            StickerGlyph(name: ticket.iconAssetName ?? StickerCatalog.pinkStamp)
                .frame(width: 48, height: 48)
                .padding(6)
                .background(RoundedRectangle(cornerRadius: 12).fill(Color.white.opacity(0.7)))
            VStack(alignment: .leading, spacing: 3) {
                Text(ticket.category == .train ? "RAILWAY TICKET" : ticket.subtitle)
                    .font(.system(size: 9, weight: .heavy, design: .rounded))
                    .foregroundStyle(theme.palette.textSecondary)
                Text(ticket.title)
                    .font(.system(size: 15, weight: .heavy, design: .rounded))
                    .foregroundStyle(theme.palette.textPrimary)
                    .lineLimit(1)
                Text(detailLine(ticket))
                    .font(.system(size: 11, weight: .medium, design: .rounded))
                    .foregroundStyle(theme.palette.textSecondary)
                    .lineLimit(1)
            }
            Spacer()
            VStack {
                StickerGlyph(name: StickerCatalog.pinkStamp)
                    .frame(width: 28, height: 28)
                Text(L10n.ticketStamp)
                    .font(.system(size: 9, weight: .bold, design: .rounded))
                    .foregroundStyle(theme.palette.textSecondary)
            }
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(theme.isCustomPhoto ? Color.white.opacity(0.7) : tint)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(theme.palette.cardBorder, lineWidth: 1.2)
        )
    }

    private func detailLine(_ ticket: TicketStub) -> String {
        var parts = [EXIFDate.dayString(ticket.date)]
        if !ticket.subtitle.isEmpty { parts.append(ticket.subtitle) }
        if let amount = ticket.amountJPY { parts.append("¥\(amount)") }
        return parts.joined(separator: " · ")
    }

    private func rowTint(_ category: TicketCategory) -> Color {
        switch category {
        case .train: return theme.palette.cardBgSecondary
        case .shrine: return theme.palette.accentPink.opacity(0.18)
        case .cafe: return theme.palette.accentGreen.opacity(0.18)
        case .other: return theme.palette.accentGold.opacity(0.2)
        }
    }
}

struct TicketEditorView: View {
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
    @State private var photo: UIImage?
    @State private var showLibrary = false

    var body: some View {
        NavigationStack {
            Form {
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
                Button(L10n.captureLibrary) { showLibrary = true }
                if let photo {
                    Image(uiImage: photo).resizable().scaledToFit().frame(height: 120)
                }
            }
            .navigationTitle(L10n.ticketAdd)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L10n.commonCancel) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(L10n.commonSave) { save() }
                }
                if existing != nil {
                    ToolbarItem(placement: .bottomBar) {
                        Button(L10n.commonDelete, role: .destructive) {
                            if let existing { store.deleteTicket(id: existing.id) }
                            dismiss()
                        }
                    }
                }
            }
            .onAppear(perform: load)
            .sheet(isPresented: $showLibrary) {
                LibraryPicker { data in
                    showLibrary = false
                    photo = PhotoImportService.makeImportedPhoto(data: data)?.image
                } onCancel: {
                    showLibrary = false
                }
                .ignoresSafeArea()
            }
        }
    }

    private func load() {
        guard let existing else { return }
        title = existing.title
        subtitle = existing.subtitle
        category = existing.category
        date = existing.date
        prefectureCode = existing.prefectureCode ?? ""
        amount = existing.amountJPY.map(String.init) ?? ""
        note = existing.note
        photo = store.image(relativePath: existing.photoRelativePath) ?? initialPhoto
    }

    private func save() {
        let stub = TicketStub(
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
        try? store.addTicket(stub, photo: photo)
        dismiss()
    }
}
