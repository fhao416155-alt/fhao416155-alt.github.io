import ImageIO
import SwiftUI
import UIKit

struct StickerOverlayEditorView: View {
    @EnvironmentObject private var theme: ThemeManager
    var image: UIImage
    @Binding var stickers: [StickerPlacement]
    var onNext: () -> Void
    var onBack: () -> Void

    @State private var autoCover = false
    @State private var suppressAutoOffReset = false
    @State private var category: StickerCategory = .face
    @State private var selectedAsset = "face_strawberry"
    @State private var selectedID: UUID?
    @State private var status = ""
    @State private var statusToken = UUID()
    @State private var isDetecting = false
    @State private var placeCounter = 0

    @State private var dragBaselines: [UUID: CGPoint] = [:]
    @State private var scaleBaselines: [UUID: Double] = [:]
    @State private var rotationBaselines: [UUID: Double] = [:]

    private let minScale: Double = 0.35
    private let maxScale: Double = 2.8

    private var selectedIndex: Int? {
        guard let selectedID else { return nil }
        return stickers.firstIndex(where: { $0.id == selectedID })
    }

    var body: some View {
        VStack(spacing: 10) {
            topBar
            autoBanner
            photoStage
            if let idx = selectedIndex {
                selectedControlsBar(index: idx)
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
            palette
        }
        .animation(.easeInOut(duration: 0.2), value: selectedID)
        .onAppear {
            if stickers.contains(where: { $0.isAuto }) {
                autoCover = true
            }
        }
    }

    private var topBar: some View {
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
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(Capsule().fill(theme.palette.primaryButtonBottom))
                .buttonStyle(.plain)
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
            Spacer(minLength: 4)
            if isDetecting {
                ProgressView()
                    .tint(.white)
                    .scaleEffect(0.85)
            }
            Toggle("", isOn: $autoCover)
                .labelsHidden()
                .fixedSize()
                .tint(theme.palette.accentGreen)
                .disabled(isDetecting)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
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
                if suppressAutoOffReset {
                    suppressAutoOffReset = false
                    return
                }
                let removedIDs = Set(stickers.filter(\.isAuto).map(\.id))
                stickers.removeAll { $0.isAuto }
                if let selectedID, removedIDs.contains(selectedID) {
                    self.selectedID = nil
                }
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
                        ) else {
                            selectedID = nil
                            return
                        }
                        addSticker(assetName: selectedAsset, at: point)
                    }

                ForEach($stickers) { $sticker in
                    stickerView($sticker, box: box)
                }

                if !status.isEmpty {
                    VStack {
                        Text(status)
                            .font(.system(size: 12, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(
                                Capsule()
                                    .fill(theme.palette.heroBannerBottom.opacity(0.94))
                                    .shadow(color: .black.opacity(0.18), radius: 6, y: 2)
                            )
                            .padding(.horizontal, 8)
                        Spacer()
                    }
                    .padding(.top, 8)
                    .allowsHitTesting(false)
                    .transition(.opacity.combined(with: .move(edge: .top)))
                } else if stickers.isEmpty {
                    VStack {
                        Spacer()
                        Text(L10n.stickerHint)
                            .font(.system(size: 11, weight: .semibold, design: .rounded))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(Capsule().fill(Color.black.opacity(0.45)))
                    }
                    .padding(.bottom, 8)
                    .allowsHitTesting(false)
                }
            }
            .coordinateSpace(name: "stickerStage")
        }
        .frame(maxWidth: .infinity)
        .frame(minHeight: 220, maxHeight: 310)
        .padding(8)
        .themedCard()
    }

    private func stickerView(_ sticker: Binding<StickerPlacement>, box: VisionCoordinateConverter.Letterbox) -> some View {
        let side = max(28, box.size.width * 0.22 * sticker.wrappedValue.scale)
        let selected = selectedID == sticker.wrappedValue.id
        let stickerID = sticker.wrappedValue.id

        return ZStack(alignment: .topTrailing) {
            StickerGlyph(name: sticker.wrappedValue.assetName)
                .frame(width: side, height: side)
                .padding(4)
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .stroke(
                            selected ? theme.palette.primaryButtonBottom : Color.clear,
                            style: StrokeStyle(lineWidth: 2, dash: [5, 3])
                        )
                )
                .rotationEffect(.radians(sticker.wrappedValue.rotationRadians))
                .contentShape(Rectangle())
                .onTapGesture {
                    selectedID = stickerID
                    selectedAsset = sticker.wrappedValue.assetName
                }

            if selected {
                Button {
                    deleteSticker(id: stickerID)
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 11, weight: .heavy))
                        .foregroundStyle(.white)
                        .frame(width: 24, height: 24)
                        .background(Circle().fill(Color(hex: "#FF4D6D")))
                        .overlay(Circle().stroke(Color.white, lineWidth: 1.8))
                        .shadow(color: .black.opacity(0.22), radius: 3, y: 1)
                }
                .buttonStyle(.plain)
                .frame(width: 34, height: 34)
                .contentShape(Rectangle())
                .offset(x: 10, y: -10)
            }
        }
        .position(
            x: box.origin.x + sticker.wrappedValue.normalizedCenterX * box.size.width,
            y: box.origin.y + sticker.wrappedValue.normalizedCenterY * box.size.height
        )
        .zIndex(selected ? 10 : 1)
        .gesture(drag(sticker, box: box))
        .simultaneousGesture(magnify(sticker))
        .simultaneousGesture(rotate(sticker))
    }

    private func selectedControlsBar(index: Int) -> some View {
        let scaleBinding = Binding<Double>(
            get: {
                guard stickers.indices.contains(index) else { return 1 }
                return stickers[index].scale
            },
            set: { newValue in
                guard stickers.indices.contains(index) else { return }
                stickers[index].scale = min(maxScale, max(minScale, newValue))
            }
        )

        return HStack(spacing: 8) {
            Text(L10n.stickerSize)
                .font(.system(size: 12, weight: .bold, design: .rounded))
                .foregroundStyle(theme.palette.textPrimary)

            Button {
                scaleBinding.wrappedValue = max(minScale, scaleBinding.wrappedValue - 0.18)
            } label: {
                Image(systemName: "minus")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(theme.palette.textTitle)
                    .frame(width: 26, height: 26)
                    .background(Circle().fill(theme.palette.cardBgSecondary))
            }
            .buttonStyle(.plain)

            Slider(value: scaleBinding, in: minScale...maxScale)
                .tint(theme.palette.primaryButtonBottom)

            Button {
                scaleBinding.wrappedValue = min(maxScale, scaleBinding.wrappedValue + 0.18)
            } label: {
                Image(systemName: "plus")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(theme.palette.textTitle)
                    .frame(width: 26, height: 26)
                    .background(Circle().fill(theme.palette.cardBgSecondary))
            }
            .buttonStyle(.plain)

            Button {
                if let id = selectedID {
                    deleteSticker(id: id)
                }
            } label: {
                Label(L10n.stickerDelete, systemImage: "trash")
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .background(Capsule().fill(Color(hex: "#FF4D6D")))
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
        .themedCard(radius: 16)
    }

    private func drag(_ sticker: Binding<StickerPlacement>, box: VisionCoordinateConverter.Letterbox) -> some Gesture {
        DragGesture(minimumDistance: 2, coordinateSpace: .named("stickerStage"))
            .onChanged { value in
                guard box.size.width > 0, box.size.height > 0 else { return }
                let id = sticker.wrappedValue.id
                if selectedID != id {
                    selectedID = id
                    selectedAsset = sticker.wrappedValue.assetName
                }
                if dragBaselines[id] == nil {
                    dragBaselines[id] = CGPoint(
                        x: sticker.wrappedValue.normalizedCenterX,
                        y: sticker.wrappedValue.normalizedCenterY
                    )
                }
                guard let start = dragBaselines[id] else { return }
                let dx = Double(value.translation.width / box.size.width)
                let dy = Double(value.translation.height / box.size.height)
                sticker.wrappedValue.normalizedCenterX = min(0.96, max(0.04, Double(start.x) + dx))
                sticker.wrappedValue.normalizedCenterY = min(0.96, max(0.04, Double(start.y) + dy))
            }
            .onEnded { _ in
                dragBaselines[sticker.wrappedValue.id] = nil
            }
    }

    private func magnify(_ sticker: Binding<StickerPlacement>) -> some Gesture {
        MagnificationGesture()
            .onChanged { value in
                let id = sticker.wrappedValue.id
                if scaleBaselines[id] == nil {
                    scaleBaselines[id] = sticker.wrappedValue.scale
                }
                let start = scaleBaselines[id] ?? sticker.wrappedValue.scale
                sticker.wrappedValue.scale = min(maxScale, max(minScale, start * Double(value)))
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
            HStack(spacing: 8) {
                Text(L10n.stickerPick)
                    .font(.system(size: 14, weight: .heavy, design: .rounded))
                    .foregroundStyle(theme.palette.textPrimary)
                Spacer()
                if !stickers.isEmpty {
                    Button {
                        if let removed = stickers.popLast() {
                            if selectedID == removed.id {
                                selectedID = stickers.last?.id
                            }
                            if !stickers.contains(where: { $0.isAuto }) && autoCover {
                                suppressAutoOffReset = true
                                autoCover = false
                            }
                        }
                    } label: {
                        Text(L10n.stickerUndo)
                            .font(.system(size: 11.5, weight: .bold, design: .rounded))
                            .foregroundStyle(theme.palette.textTitle)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 4)
                            .background(Capsule().fill(theme.palette.cardBgSecondary))
                    }
                    .buttonStyle(.plain)

                    Button {
                        stickers.removeAll()
                        selectedID = nil
                        if autoCover {
                            suppressAutoOffReset = true
                            autoCover = false
                        }
                        status = ""
                    } label: {
                        Text(L10n.stickerClear)
                            .font(.system(size: 11.5, weight: .bold, design: .rounded))
                            .foregroundStyle(theme.palette.accentPink)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 4)
                            .background(Capsule().fill(theme.palette.accentPink.opacity(0.14)))
                    }
                    .buttonStyle(.plain)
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
                        addStickerAtStaggeredCenter(assetName: item.assetName)
                    } label: {
                        StickerGlyph(name: item.assetName)
                            .padding(6)
                            .frame(maxWidth: .infinity)
                            .frame(height: 58)
                            .background(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .fill(theme.palette.cardBgSecondary)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .stroke(
                                        selectedAsset == item.assetName ? theme.palette.primaryButtonBottom : Color.clear,
                                        lineWidth: 2
                                    )
                            )
                    }
                    .buttonStyle(.plain)
                }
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

    private func addStickerAtStaggeredCenter(assetName: String) {
        let offsets: [(Double, Double)] = [
            (0.0, 0.0),
            (0.10, -0.08),
            (-0.10, 0.08),
            (0.10, 0.09),
            (-0.10, -0.09),
            (0.0, -0.13),
            (0.0, 0.13),
            (0.14, 0.0),
            (-0.14, 0.0)
        ]
        let (dx, dy) = offsets[placeCounter % offsets.count]
        placeCounter += 1
        let point = CGPoint(
            x: min(0.85, max(0.15, 0.5 + dx)),
            y: min(0.85, max(0.15, 0.5 + dy))
        )
        addSticker(assetName: assetName, at: point)
    }

    private func addSticker(assetName: String, at point: CGPoint) {
        let sticker = StickerPlacement(
            assetName: assetName,
            normalizedCenterX: min(0.96, max(0.04, Double(point.x))),
            normalizedCenterY: min(0.96, max(0.04, Double(point.y)))
        )
        stickers.append(sticker)
        selectedID = sticker.id
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    private func deleteSticker(id: UUID) {
        stickers.removeAll { $0.id == id }
        if selectedID == id {
            selectedID = nil
        }
        if !stickers.contains(where: { $0.isAuto }) && autoCover {
            suppressAutoOffReset = true
            autoCover = false
        }
    }

    private func showStatus(_ message: String, autoHideAfter seconds: TimeInterval = 4.0) {
        let token = UUID()
        statusToken = token
        withAnimation(.easeInOut(duration: 0.2)) {
            status = message
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds) {
            if statusToken == token {
                withAnimation(.easeInOut(duration: 0.25)) {
                    status = ""
                }
            }
        }
    }

    private func detectAndCover() {
        let cgImage: CGImage?
        let orientation: CGImagePropertyOrientation
        if let raw = image.cgImage {
            cgImage = raw
            orientation = Self.cgImageOrientation(from: image.imageOrientation)
        } else {
            let renderer = UIGraphicsImageRenderer(size: image.size)
            let rendered = renderer.image { _ in
                image.draw(in: CGRect(origin: .zero, size: image.size))
            }
            cgImage = rendered.cgImage
            orientation = .up
        }

        guard let targetCGImage = cgImage else {
            suppressAutoOffReset = true
            withAnimation(.easeInOut(duration: 0.2)) {
                autoCover = false
            }
            showStatus(L10n.stickerNone)
            return
        }

        let currentAsset = selectedAsset
        let aspectRatio = image.size.height / max(image.size.width, 1)
        isDetecting = true

        DispatchQueue.global(qos: .userInitiated).async {
            let faces = (try? FaceDetectionService.detect(cgImage: targetCGImage, orientation: orientation)) ?? []
            DispatchQueue.main.async {
                isDetecting = false
                stickers.removeAll { $0.isAuto }
                if faces.isEmpty {
                    suppressAutoOffReset = true
                    withAnimation(.easeInOut(duration: 0.25)) {
                        autoCover = false
                    }
                    UINotificationFeedbackGenerator().notificationOccurred(.warning)
                    showStatus(L10n.stickerNone, autoHideAfter: 4.5)
                    return
                }
                for face in faces {
                    let rect = face.topLeftNormalized
                    let faceWidthFraction = max(rect.width, rect.height * aspectRatio)
                    let scale = min(2.6, max(0.5, (faceWidthFraction * 1.35) / 0.22))
                    stickers.append(
                        StickerPlacement(
                            assetName: currentAsset,
                            normalizedCenterX: min(0.96, max(0.04, rect.midX)),
                            normalizedCenterY: min(0.96, max(0.04, rect.midY)),
                            scale: scale,
                            isAuto: true,
                            faceX: rect.origin.x,
                            faceY: rect.origin.y,
                            faceW: rect.width,
                            faceH: rect.height
                        )
                    )
                }
                UINotificationFeedbackGenerator().notificationOccurred(.success)
                showStatus(L10n.stickerDetected(faces.count), autoHideAfter: 4.0)
            }
        }
    }

    private static func cgImageOrientation(from orientation: UIImage.Orientation) -> CGImagePropertyOrientation {
        switch orientation {
        case .up: return .up
        case .down: return .down
        case .left: return .left
        case .right: return .right
        case .upMirrored: return .upMirrored
        case .downMirrored: return .downMirrored
        case .leftMirrored: return .leftMirrored
        case .rightMirrored: return .rightMirrored
        @unknown default: return .up
        }
    }
}
