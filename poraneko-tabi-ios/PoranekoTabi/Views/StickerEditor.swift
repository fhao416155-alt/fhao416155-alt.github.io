import SwiftUI
import UIKit

struct StickerOverlayEditorView: View {
    @EnvironmentObject private var theme: ThemeManager
    var image: UIImage
    @Binding var stickers: [StickerPlacement]
    var onNext: () -> Void
    var onBack: () -> Void

    @State private var autoCover = false
    @State private var category: StickerCategory = .face
    @State private var selectedAsset = "face_strawberry"
    @State private var selectedID: UUID?
    @State private var status = ""
    @State private var isDetecting = false

    var body: some View {
        VStack(spacing: 12) {
            HStack {
                Button(action: onBack) {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(theme.palette.textTitle)
                        .frame(width: 36, height: 36)
                        .background(Circle().fill(theme.palette.cardBg))
                }
                .buttonStyle(.plain)
                Spacer()
                Text(L10n.stickerTitle)
                    .font(.system(size: 16, weight: .heavy, design: .rounded))
                    .foregroundStyle(theme.palette.textTitle)
                    .lineLimit(1)
                Spacer()
                Button(L10n.stickerSave, action: onNext)
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(Capsule().fill(theme.palette.primaryButtonBottom))
                    .buttonStyle(.plain)
            }
            autoBanner
            photoStage
            palette
        }
    }

    private var autoBanner: some View {
        HStack(spacing: 8) {
            Text(L10n.stickerAuto)
                .font(.system(size: 11, weight: .heavy, design: .rounded))
                .foregroundStyle(.white)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(Capsule().fill(theme.palette.primaryButtonBottom))
            Text(L10n.stickerAutoSub)
                .font(.system(size: 12, weight: .semibold, design: .rounded))
                .foregroundStyle(theme.palette.heroBannerSub)
                .lineLimit(2)
            Spacer()
            Toggle("", isOn: $autoCover)
                .labelsHidden()
                .tint(theme.palette.accentGreen)
        }
        .padding(10)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [theme.palette.heroBannerTop, theme.palette.heroBannerBottom],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                )
        )
        .onChange(of: autoCover) { enabled in
            if enabled {
                detectAndCover()
            } else {
                stickers.removeAll { $0.isAuto }
                status = ""
            }
        }
    }

    private var photoStage: some View {
        GeometryReader { geo in
            let box = VisionCoordinateConverter.aspectFitLetterbox(imageSize: image.size, viewSize: geo.size)
            ZStack {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .frame(width: geo.size.width, height: geo.size.height)
                    .contentShape(Rectangle())
                    .onTapGesture { location in
                        guard let point = VisionCoordinateConverter.imageNormalizedPoint(
                            viewPoint: location,
                            imageSize: image.size,
                            viewSize: geo.size
                        ) else { return }
                        let sticker = StickerPlacement(
                            assetName: selectedAsset,
                            normalizedCenterX: point.x,
                            normalizedCenterY: point.y
                        )
                        stickers.append(sticker)
                        selectedID = sticker.id
                    }
                ForEach($stickers) { $sticker in
                    stickerView($sticker, box: box)
                }
                if !status.isEmpty {
                    VStack {
                        HStack {
                            Text(status)
                                .font(.system(size: 11, weight: .bold, design: .rounded))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(Capsule().fill(theme.palette.heroBannerBottom.opacity(0.9)))
                            Spacer()
                        }
                        Spacer()
                    }
                    .padding(8)
                    .allowsHitTesting(false)
                }
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: 320)
        .padding(8)
        .themedCard()
    }

    private func stickerView(_ sticker: Binding<StickerPlacement>, box: VisionCoordinateConverter.Letterbox) -> some View {
        let side = box.size.width * 0.22 * sticker.wrappedValue.scale
        let selected = selectedID == sticker.wrappedValue.id
        return StickerGlyph(name: sticker.wrappedValue.assetName)
            .frame(width: side, height: side)
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(selected ? theme.palette.primaryButtonBottom : Color.clear, style: StrokeStyle(lineWidth: 1.5, dash: [4, 3]))
            )
            .rotationEffect(.radians(sticker.wrappedValue.rotationRadians))
            .position(
                x: box.origin.x + sticker.wrappedValue.normalizedCenterX * box.size.width,
                y: box.origin.y + sticker.wrappedValue.normalizedCenterY * box.size.height
            )
            .gesture(drag(sticker, box: box))
            .simultaneousGesture(magnify(sticker))
            .simultaneousGesture(rotate(sticker))
            .onTapGesture {
                selectedID = sticker.wrappedValue.id
                selectedAsset = sticker.wrappedValue.assetName
            }
    }

    private func drag(_ sticker: Binding<StickerPlacement>, box: VisionCoordinateConverter.Letterbox) -> some Gesture {
        DragGesture()
            .onChanged { value in
                guard box.size.width > 0, box.size.height > 0 else { return }
                if sticker.wrappedValue.faceW == nil {
                    // Capture the start in unused face fields only for the gesture baseline via translation from the current value each tick is unstable.
                }
                let proposedX = sticker.wrappedValue.normalizedCenterX + value.translation.width / box.size.width
                let proposedY = sticker.wrappedValue.normalizedCenterY + value.translation.height / box.size.height
                // DragGesture translation is cumulative from the start, so apply it against a stored baseline.
                applyDrag(sticker, translation: value.translation, box: box, proposedFallbackX: proposedX, proposedFallbackY: proposedY)
            }
            .onEnded { _ in
                dragBaselines[sticker.wrappedValue.id] = nil
            }
    }

    @State private var dragBaselines: [UUID: CGPoint] = [:]
    @State private var scaleBaselines: [UUID: Double] = [:]
    @State private var rotationBaselines: [UUID: Double] = [:]

    private func applyDrag(
        _ sticker: Binding<StickerPlacement>,
        translation: CGSize,
        box: VisionCoordinateConverter.Letterbox,
        proposedFallbackX: Double,
        proposedFallbackY: Double
    ) {
        let id = sticker.wrappedValue.id
        if dragBaselines[id] == nil {
            dragBaselines[id] = CGPoint(x: sticker.wrappedValue.normalizedCenterX, y: sticker.wrappedValue.normalizedCenterY)
        }
        let start = dragBaselines[id] ?? CGPoint(x: proposedFallbackX, y: proposedFallbackY)
        let dx = Double(translation.width / box.size.width)
        let dy = Double(translation.height / box.size.height)
        sticker.wrappedValue.normalizedCenterX = min(1, max(0, Double(start.x) + dx))
        sticker.wrappedValue.normalizedCenterY = min(1, max(0, Double(start.y) + dy))
    }

    private func magnify(_ sticker: Binding<StickerPlacement>) -> some Gesture {
        MagnificationGesture()
            .onChanged { value in
                let id = sticker.wrappedValue.id
                if scaleBaselines[id] == nil {
                    scaleBaselines[id] = sticker.wrappedValue.scale
                }
                let start = scaleBaselines[id] ?? sticker.wrappedValue.scale
                sticker.wrappedValue.scale = min(4, max(0.25, start * Double(value)))
            }
            .onEnded { _ in
                scaleBaselines[sticker.wrappedValue.id] = nil
            }
    }

    private func rotate(_ sticker: Binding<StickerPlacement>) -> some Gesture {
        RotationGesture()
            .onChanged { value in
                let id = sticker.wrappedValue.id
                if rotationBaselines[id] == nil {
                    rotationBaselines[id] = sticker.wrappedValue.rotationRadians
                }
                let start = rotationBaselines[id] ?? sticker.wrappedValue.rotationRadians
                sticker.wrappedValue.rotationRadians = start + value.radians
            }
            .onEnded { _ in
                rotationBaselines[sticker.wrappedValue.id] = nil
            }
    }

    private var palette: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(L10n.stickerPick)
                    .font(.system(size: 14, weight: .heavy, design: .rounded))
                    .foregroundStyle(theme.palette.textPrimary)
                Spacer()
                if selectedID != nil {
                    Button(L10n.stickerDelete) {
                        stickers.removeAll { $0.id == selectedID }
                        selectedID = nil
                    }
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .foregroundStyle(theme.palette.accentPink)
                }
            }
            HStack(spacing: 6) {
                categoryChip(.face, L10n.stickerFace)
                categoryChip(.weather, L10n.stickerWeather)
                categoryChip(.souvenir, L10n.stickerSouvenir)
            }
            let items = StickerCatalog.items(in: category)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 4), spacing: 8) {
                ForEach(items) { item in
                    Button {
                        selectedAsset = item.assetName
                        if let selectedID, let index = stickers.firstIndex(where: { $0.id == selectedID }) {
                            stickers[index].assetName = item.assetName
                        }
                    } label: {
                        StickerGlyph(name: item.assetName)
                            .padding(6)
                            .frame(height: 64)
                            .background(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .fill(theme.palette.cardBgSecondary)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .stroke(selectedAsset == item.assetName ? theme.palette.primaryButtonBottom : Color.clear, lineWidth: 2)
                            )
                    }
                    .buttonStyle(.plain)
                }
            }
            if isDetecting {
                ProgressView()
            }
        }
        .padding(12)
        .themedCard()
    }

    private func categoryChip(_ value: StickerCategory, _ title: String) -> some View {
        Button {
            category = value
        } label: {
            Text(title)
                .font(.system(size: 12, weight: .bold, design: .rounded))
                .foregroundStyle(category == value ? Color.white : theme.palette.textSecondary)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(Capsule().fill(category == value ? theme.palette.primaryButtonBottom : theme.palette.cardBgSecondary))
        }
        .buttonStyle(.plain)
    }

    private func detectAndCover() {
        guard let cgImage = image.cgImage else {
            status = L10n.stickerNone
            return
        }
        isDetecting = true
        let oriented = cgImage
        DispatchQueue.global(qos: .userInitiated).async {
            let faces = (try? FaceDetectionService.detect(cgImage: oriented, orientation: .up)) ?? []
            DispatchQueue.main.async {
                isDetecting = false
                stickers.removeAll { $0.isAuto }
                if faces.isEmpty {
                    status = L10n.stickerNone
                    autoCover = false
                    return
                }
                for (index, face) in faces.enumerated() {
                    let rect = face.topLeftNormalized
                    let asset = StickerCatalog.faceCoverAssets[index % StickerCatalog.faceCoverAssets.count]
                    let scale = min(2.6, max(0.45, (rect.width * 1.35) / 0.22))
                    stickers.append(
                        StickerPlacement(
                            assetName: asset,
                            normalizedCenterX: rect.midX,
                            normalizedCenterY: rect.midY,
                            scale: scale,
                            isAuto: true,
                            faceX: rect.origin.x,
                            faceY: rect.origin.y,
                            faceW: rect.width,
                            faceH: rect.height
                        )
                    )
                }
                status = L10n.stickerDetected(faces.count)
            }
        }
    }
}
