import Photos
import SwiftUI
import UIKit

struct LongImageExportView: View {
    @EnvironmentObject private var store: LocalStore
    @EnvironmentObject private var theme: ThemeManager
    @Environment(\.dismiss) private var dismiss

    @State private var selected: Set<UUID> = []
    @State private var useScrapbook = false
    @State private var rendered: UIImage?
    @State private var shareURL: URL?
    @State private var message: String?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text(L10n.exportTitle)
                        .font(.system(size: 22, weight: .heavy, design: .rounded))
                        .foregroundStyle(theme.palette.textTitle)
                    Picker("", selection: $useScrapbook) {
                        Text(L10n.exportWarm).tag(false)
                        Text(L10n.exportScrap).tag(true)
                    }
                    .pickerStyle(.segmented)
                    ForEach(store.entries) { entry in
                        Button {
                            if selected.contains(entry.id) {
                                selected.remove(entry.id)
                            } else {
                                selected.insert(entry.id)
                            }
                        } label: {
                            HStack {
                                Image(systemName: selected.contains(entry.id) ? "checkmark.circle.fill" : "circle")
                                    .foregroundStyle(theme.palette.primaryButtonBottom)
                                EntryPhoto(entry: entry)
                                    .frame(width: 54, height: 54)
                                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                                Text(entry.placeLine)
                                    .foregroundStyle(theme.palette.textPrimary)
                                Spacer()
                            }
                        }
                        .buttonStyle(.plain)
                    }
                    if let rendered {
                        Image(uiImage: rendered)
                            .resizable()
                            .scaledToFit()
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                    if let message {
                        Text(message)
                            .foregroundStyle(theme.palette.accentGreen)
                    }
                    HStack {
                        Button(L10n.exportSave) { save() }
                            .buttonStyle(.borderedProminent)
                            .tint(theme.palette.primaryButtonBottom)
                        if let shareURL {
                            ShareLink(item: shareURL) {
                                Text(L10n.exportShare)
                            }
                        }
                    }
                }
                .padding(18)
            }
            .background(theme.palette.bgTop.ignoresSafeArea())
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L10n.commonClose) { dismiss() }
                }
            }
            .onAppear {
                if selected.isEmpty {
                    selected = Set(store.entries.map(\.id))
                }
            }
        }
    }

    private var chosenEntries: [JournalEntry] {
        store.entries.filter { selected.contains($0.id) }
    }

    private func save() {
        let entries = chosenEntries
        guard !entries.isEmpty else {
            message = L10n.exportEmpty
            return
        }
        let templateName = useScrapbook ? "long_collage_scrapbook" : "long_collage_warm_gold"
        let template = UIImage(named: templateName)
        let cards = entries.map { entry in
            ExportCard(
                entry: entry,
                image: store.image(for: entry),
                frame: FrameCatalog.load().first { $0.id == entry.frameID } ?? FrameCatalog.load().first
            )
        }
        let strip = LongImageStrip(
            cards: cards,
            template: template,
            palette: theme.palette,
            visited: store.visitedPrefectureCodes.count,
            title: L10n.homeTitle,
            footer: L10n.exportFooter
        )
        let renderer = ImageRenderer(content: strip)
        renderer.scale = 3
        renderer.isOpaque = true
        guard let image = renderer.uiImage else { return }
        rendered = image
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("poraneko-memory.jpg")
        if let data = image.jpegData(compressionQuality: 0.92) {
            try? data.write(to: url)
            shareURL = url
        }
        Task {
            let ok = await PhotoLibrarySaver.save(image)
            message = ok ? L10n.exportSaved : L10n.exportEmpty
        }
    }
}

struct ExportCard: Identifiable {
    var entry: JournalEntry
    var image: UIImage?
    var frame: PolaroidFrame?
    var id: UUID { entry.id }
}

struct LongImageStrip: View {
    var cards: [ExportCard]
    var template: UIImage?
    var palette: ThemePalette
    var visited: Int
    var title: String
    var footer: String

    private var cardHeight: CGFloat { 390 * (1440 / 1170) }
    private var height: CGFloat { 280 + CGFloat(cards.count) * (cardHeight * 0.72 + 28) + 80 }

    var body: some View {
        ZStack(alignment: .top) {
            LinearGradient(colors: [palette.bgTop, palette.bgBottom], startPoint: .top, endPoint: .bottom)
            if let template {
                Image(uiImage: template)
                    .resizable()
                    .frame(width: 390, height: 390 * (2532 / 1170))
            }
            VStack(spacing: 16) {
                VStack(spacing: 6) {
                    Text(title)
                        .font(.system(size: 28, weight: .heavy, design: .rounded))
                        .foregroundStyle(palette.textTitle)
                    Text("\(visited)/47")
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                        .foregroundStyle(palette.textSecondary)
                }
                .padding(.top, 36)
                ForEach(cards) { card in
                    if let frame = card.frame {
                        FramedPhoto(frame: frame) {
                            if let image = card.image {
                                Image(uiImage: image).resizable().scaledToFill()
                            } else {
                                ToriiIllustration()
                            }
                        }
                        .padding(.horizontal, 28)
                    }
                    Text(card.entry.placeLine)
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                        .foregroundStyle(palette.textPrimary)
                }
                Text(footer)
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundStyle(palette.textSecondary)
                    .padding(.bottom, 24)
            }
        }
        .frame(width: 390, height: max(844, height))
    }
}

enum PhotoLibrarySaver {
    static func save(_ image: UIImage) async -> Bool {
        let status = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
        guard status == .authorized || status == .limited else { return false }
        let modern = await withCheckedContinuation { continuation in
            PHPhotoLibrary.shared().performChanges {
                PHAssetChangeRequest.creationRequestForAsset(from: image)
            } completionHandler: { success, _ in
                continuation.resume(returning: success)
            }
        }
        if modern { return true }
        return await LegacyPhotoSaver().save(image)
    }
}

final class LegacyPhotoSaver: NSObject {
    private var continuation: CheckedContinuation<Bool, Never>?

    func save(_ image: UIImage) async -> Bool {
        await withCheckedContinuation { continuation in
            self.continuation = continuation
            UIImageWriteToSavedPhotosAlbum(image, self, #selector(finish(_:didFinishSavingWithError:contextInfo:)), nil)
        }
    }

    @objc private func finish(_ image: UIImage, didFinishSavingWithError error: Error?, contextInfo: UnsafeRawPointer?) {
        continuation?.resume(returning: error == nil)
        continuation = nil
    }
}
