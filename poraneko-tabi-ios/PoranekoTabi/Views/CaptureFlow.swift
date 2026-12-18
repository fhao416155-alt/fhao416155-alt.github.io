import SwiftUI
import UIKit

struct ImportDraft {
    var image: UIImage?
    var existingID: UUID?
    var captureDate: Date
    var latitude: Double?
    var longitude: Double?
    var prefectureCode: String?
    var city: String
    var spotName: String
    var weather: WeatherSymbol
    var companions: [String]
    var moodTags: [String]
    var foodNotes: String
    var spotNotes: String
    var costJPY: Int?
    var rating: Int
    var stickers: [StickerPlacement]
    var frameID: String
    var isFavorite: Bool
    var isDemo: Bool

    static var blank: ImportDraft {
        ImportDraft(
            image: nil,
            existingID: nil,
            captureDate: Date(),
            latitude: nil,
            longitude: nil,
            prefectureCode: nil,
            city: "",
            spotName: "",
            weather: .sunny,
            companions: [],
            moodTags: [],
            foodNotes: "",
            spotNotes: "",
            costJPY: nil,
            rating: 0,
            stickers: [],
            frameID: "frame_polaroid_cream",
            isFavorite: false,
            isDemo: false
        )
    }

    init(photo: ImportedPhoto) {
        image = photo.image
        existingID = nil
        captureDate = photo.metadata.dateTimeOriginal ?? Date()
        latitude = photo.metadata.latitude
        longitude = photo.metadata.longitude
        prefectureCode = nil
        city = ""
        spotName = ""
        weather = .sunny
        companions = []
        moodTags = []
        foodNotes = ""
        spotNotes = ""
        costJPY = nil
        rating = 0
        stickers = []
        frameID = "frame_polaroid_cream"
        isFavorite = false
        isDemo = false
    }

    init(entry: JournalEntry, image: UIImage?) {
        self.image = image
        existingID = entry.id
        captureDate = entry.captureDate
        latitude = entry.latitude
        longitude = entry.longitude
        prefectureCode = entry.prefectureCode
        city = entry.city
        spotName = entry.spotName
        weather = entry.weather
        companions = entry.companions
        moodTags = entry.moodTags
        foodNotes = entry.foodNotes
        spotNotes = entry.spotNotes
        costJPY = entry.costJPY
        rating = entry.rating
        stickers = entry.stickers
        frameID = entry.frameID
        isFavorite = entry.isFavorite
        isDemo = entry.isDemo
    }

    init(
        image: UIImage?,
        existingID: UUID?,
        captureDate: Date,
        latitude: Double?,
        longitude: Double?,
        prefectureCode: String?,
        city: String,
        spotName: String,
        weather: WeatherSymbol,
        companions: [String],
        moodTags: [String],
        foodNotes: String,
        spotNotes: String,
        costJPY: Int?,
        rating: Int,
        stickers: [StickerPlacement],
        frameID: String,
        isFavorite: Bool,
        isDemo: Bool
    ) {
        self.image = image
        self.existingID = existingID
        self.captureDate = captureDate
        self.latitude = latitude
        self.longitude = longitude
        self.prefectureCode = prefectureCode
        self.city = city
        self.spotName = spotName
        self.weather = weather
        self.companions = companions
        self.moodTags = moodTags
        self.foodNotes = foodNotes
        self.spotNotes = spotNotes
        self.costJPY = costJPY
        self.rating = rating
        self.stickers = stickers
        self.frameID = frameID
        self.isFavorite = isFavorite
        self.isDemo = isDemo
    }

    func makeEntry(fallback: JournalEntry?) -> JournalEntry {
        JournalEntry(
            id: existingID ?? UUID(),
            createdAt: fallback?.createdAt ?? Date(),
            updatedAt: Date(),
            photoRelativePath: fallback?.photoRelativePath ?? "",
            compositedRelativePath: fallback?.compositedRelativePath,
            captureDate: captureDate,
            latitude: latitude,
            longitude: longitude,
            prefectureCode: prefectureCode,
            city: city,
            spotName: spotName,
            weather: weather,
            companions: companions,
            moodTags: moodTags,
            foodNotes: foodNotes,
            spotNotes: spotNotes,
            costJPY: costJPY,
            rating: rating,
            stickers: stickers,
            frameID: frameID,
            isFavorite: isFavorite,
            linkedTicketID: fallback?.linkedTicketID,
            isDemo: isDemo
        )
    }
}

enum CaptureStep {
    case frame
    case stickers
    case details
}

private enum CaptureToolTab: String, CaseIterable, Identifiable {
    case frame
    case beauty
    case style

    var id: String { rawValue }

    var title: String {
        switch self {
        case .frame: return L10n.captureTabFrame
        case .beauty: return L10n.captureTabBeauty
        case .style: return L10n.captureTabStyle
        }
    }

    var icon: String {
        switch self {
        case .frame: return "photo.artframe"
        case .beauty: return "wand.and.stars"
        case .style: return "paintbrush.pointed"
        }
    }
}

struct CaptureFlowView: View {
    @EnvironmentObject private var store: LocalStore
    @EnvironmentObject private var theme: ThemeManager
    @Environment(\.dismiss) private var dismiss
    @State private var draft = ImportDraft.blank
    @State private var originalImage: UIImage?
    @State private var detectedFaces: [FaceBeautyLandmarks] = []
    @State private var hasCompletedFaceScan = false
    @State private var beautySettings = BeautySettings.off
    @State private var selectedStyle: PhotoStylePreset = .original
    @State private var isComparingOriginal = false
    @State private var isProcessing = false
    @State private var activeTool: CaptureToolTab = .frame
    @State private var processingTask: Task<Void, Never>?
    @State private var didLoadUITestSample = false

    @State private var step: CaptureStep = .frame
    @State private var showLibrary = false
    @State private var showCamera = false
    @State private var cameraMessage = false

    private var frames: [PolaroidFrame] { FrameCatalog.load() }
    private var selectedFrame: PolaroidFrame? {
        frames.first { $0.id == draft.frameID } ?? frames.first
    }

    private var hasActiveEnhancement: Bool {
        beautySettings.hasAnyEffect || selectedStyle != .original
    }

    private var displayedImage: UIImage? {
        if isComparingOriginal, let originalImage {
            return originalImage
        }
        return draft.image ?? originalImage
    }

    var body: some View {
        ZStack {
            AppCanvas()
            VStack(spacing: 10) {
                switch step {
                case .frame:
                    frameStep
                case .stickers:
                    if let image = draft.image {
                        StickerOverlayEditorView(image: image, stickers: $draft.stickers) {
                            step = .details
                        } onBack: {
                            step = .frame
                        }
                    }
                case .details:
                    EntryEditorView(draft: draft, mode: draft.existingID == nil ? .create : .edit) {
                        dismiss()
                    } onBack: {
                        step = .stickers
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
        }
        .onAppear {
            loadUITestSampleIfNeeded()
        }
        .onChange(of: beautySettings) { _ in
            isComparingOriginal = false
            scheduleProcessing()
        }
        .onChange(of: selectedStyle) { _ in
            isComparingOriginal = false
            scheduleProcessing()
        }
        .sheet(isPresented: $showLibrary) {
            LibraryPicker { data in
                showLibrary = false
                if let photo = PhotoImportService.makeImportedPhoto(data: data) {
                    adopt(photo)
                }
            } onCancel: {
                showLibrary = false
            }
            .ignoresSafeArea()
        }
        .sheet(isPresented: $showCamera) {
            CameraPicker { image, metadata in
                showCamera = false
                adoptCamera(image, metadata: metadata)
            } onCancel: {
                showCamera = false
            }
            .ignoresSafeArea()
        }
        .alert(L10n.captureNoCamera, isPresented: $cameraMessage) {
            Button(L10n.commonClose, role: .cancel) {}
        }
    }

    private var frameStep: some View {
        VStack(spacing: 7) {
            ScreenHeader(title: L10n.captureTitle, trailing: L10n.captureNext) {
                guard draft.image != nil else { return }
                commitFullResolutionAndProceed()
            }
            if let frame = selectedFrame {
                CapturePolaroidPreview(
                    frameID: frame.id,
                    image: displayedImage,
                    isProcessing: isProcessing
                )
                .frame(maxWidth: .infinity)
                .frame(maxHeight: activeTool == .beauty ? 355 : 405)
            }
            if draft.image == nil {
                Text(L10n.captureNeedPhoto)
                    .font(.system(size: 13, weight: .medium, design: .rounded))
                    .foregroundStyle(theme.palette.textSecondary)
            } else {
                HStack(spacing: 8) {
                    Text(draft.spotName.isEmpty ? L10n.homeTitle : draft.placeLine)
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                        .foregroundStyle(theme.palette.textPrimary)
                        .lineLimit(1)
                    if originalImage != nil && hasActiveEnhancement {
                        Spacer()
                        Text(isComparingOriginal ? L10n.beautyShowingOriginal : L10n.beautyShowingEdited)
                            .font(.system(size: 10, weight: .heavy, design: .rounded))
                            .foregroundStyle(isComparingOriginal ? theme.palette.textSecondary : theme.palette.primaryButtonBottom)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background(Capsule().fill(theme.palette.cardBg))
                            .overlay(Capsule().stroke(theme.palette.cardBorder, lineWidth: 1))
                            .accessibilityIdentifier("beauty.statusBadge")
                        Button {
                            isComparingOriginal.toggle()
                        } label: {
                            Label(
                                isComparingOriginal ? L10n.beautyShowingEdited : L10n.beautyCompareOriginal,
                                systemImage: isComparingOriginal ? "sparkles" : "eye"
                            )
                            .font(.system(size: 11, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 4)
                            .background(
                                Capsule().fill(
                                    LinearGradient(
                                        colors: [theme.palette.primaryButtonTop, theme.palette.primaryButtonBottom],
                                        startPoint: .top,
                                        endPoint: .bottom
                                    )
                                )
                            )
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("beauty.compare")
                    }
                }
                .padding(.horizontal, 4)
            }
            toolPanel
            HStack {
                sourceButton("photo.on.rectangle") { showLibrary = true }
                Spacer()
                Button {
                    openCamera()
                } label: {
                    Circle()
                        .fill(
                            LinearGradient(
                                colors: [theme.palette.primaryButtonTop, theme.palette.primaryButtonBottom],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .frame(width: 58, height: 58)
                        .overlay(Circle().stroke(Color.white, lineWidth: 3.5))
                        .shadow(color: theme.palette.primaryButtonShadow.opacity(0.35), radius: 6, y: 3)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(L10n.captureCamera)
                Spacer()
                sourceButton("camera") { openCamera() }
            }
            .padding(.bottom, 4)
        }
    }

    private var toolPanel: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                ForEach(CaptureToolTab.allCases) { tab in
                    let isSelected = activeTool == tab
                    Button {
                        activeTool = tab
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: tab.icon)
                                .font(.system(size: 11, weight: .bold))
                            Text(tab.title)
                                .font(.system(size: 12, weight: .heavy, design: .rounded))
                                .lineLimit(1)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                        .foregroundStyle(isSelected ? .white : theme.palette.textPrimary)
                        .background(
                            Capsule().fill(
                                isSelected
                                    ? LinearGradient(
                                        colors: [theme.palette.primaryButtonTop, theme.palette.primaryButtonBottom],
                                        startPoint: .top,
                                        endPoint: .bottom
                                    )
                                    : LinearGradient(
                                        colors: [theme.palette.cardBgSecondary, theme.palette.cardBgSecondary],
                                        startPoint: .top,
                                        endPoint: .bottom
                                    )
                            )
                        )
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("capture.tab.\(tab.rawValue)")
                }
            }

            switch activeTool {
            case .frame:
                frameChooserContent
            case .beauty:
                beautyPanelContent
            case .style:
                stylePanelContent
            }
        }
        .padding(10)
        .themedCard()
    }

    private var frameChooserContent: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(L10n.captureFrames)
                    .font(.system(size: 13, weight: .heavy, design: .rounded))
                    .foregroundStyle(theme.palette.textPrimary)
                Spacer()
                Text(L10n.captureKinds(frames.count))
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .foregroundStyle(theme.palette.textSecondary)
            }
            HStack(spacing: 8) {
                ForEach(frames) { frame in
                    Button {
                        draft.frameID = frame.id
                    } label: {
                        VStack(spacing: 4) {
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .stroke(draft.frameID == frame.id ? theme.palette.primaryButtonBottom : theme.palette.cardBorder, lineWidth: draft.frameID == frame.id ? 2 : 1)
                                .background(
                                    RoundedRectangle(cornerRadius: 8).fill(theme.palette.cardBgSecondary)
                                )
                                .frame(height: 58)
                            Text(frame.localizedName)
                                .font(.system(size: 10, weight: .bold, design: .rounded))
                                .foregroundStyle(theme.palette.textSecondary)
                                .lineLimit(1)
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var beautyPanelContent: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(L10n.beautyToggle)
                    .font(.system(size: 13, weight: .heavy, design: .rounded))
                    .foregroundStyle(theme.palette.textPrimary)
                Spacer()
                Toggle("", isOn: Binding(
                    get: { beautySettings.isEnabled },
                    set: { enabled in
                        if enabled {
                            if !beautySettings.hasAnyEffect {
                                beautySettings = .naturalDefault
                            } else {
                                beautySettings.isEnabled = true
                            }
                        } else {
                            beautySettings.isEnabled = false
                        }
                    }
                ))
                .labelsHidden()
                .tint(theme.palette.primaryButtonBottom)
                .accessibilityIdentifier("beauty.toggle")

                Button(L10n.beautyReset) {
                    beautySettings = .off
                }
                .font(.system(size: 11, weight: .bold, design: .rounded))
                .foregroundStyle(theme.palette.textSecondary)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(Capsule().fill(theme.palette.cardBgSecondary))
                .buttonStyle(.plain)
                .accessibilityIdentifier("beauty.reset")
            }

            VStack(spacing: 4) {
                beautySliderRow(title: L10n.beautySmooth, value: $beautySettings.smooth, id: "beauty.slider.smooth")
                beautySliderRow(title: L10n.beautyWhiten, value: $beautySettings.whiten, id: "beauty.slider.whiten")
                beautySliderRow(title: L10n.beautyBrighten, value: $beautySettings.brighten, id: "beauty.slider.brighten")
                beautySliderRow(title: L10n.beautySlimFace, value: $beautySettings.slimFace, id: "beauty.slider.slimFace")
                beautySliderRow(title: L10n.beautyBigEyes, value: $beautySettings.bigEyes, id: "beauty.slider.bigEyes")
            }
            .disabled(!beautySettings.isEnabled)
            .opacity(beautySettings.isEnabled ? 1 : 0.45)

            if originalImage != nil && hasCompletedFaceScan && detectedFaces.isEmpty {
                Text(L10n.beautyNoFaceHint)
                    .font(.system(size: 10, weight: .medium, design: .rounded))
                    .foregroundStyle(theme.palette.textSecondary)
                    .lineLimit(2)
                    .accessibilityIdentifier("beauty.noFaceHint")
            }
        }
    }

    private func beautySliderRow(title: String, value: Binding<Double>, id: String) -> some View {
        HStack(spacing: 8) {
            Text(title)
                .font(.system(size: 11, weight: .bold, design: .rounded))
                .foregroundStyle(theme.palette.textPrimary)
                .frame(width: 54, alignment: .leading)
                .lineLimit(1)
            Slider(value: value, in: 0...1)
                .tint(theme.palette.primaryButtonBottom)
                .accessibilityIdentifier(id)
            Text("\(Int(round(value.wrappedValue * 100)))%")
                .font(.system(size: 10, weight: .bold, design: .rounded))
                .foregroundStyle(theme.palette.textSecondary)
                .frame(width: 32, alignment: .trailing)
        }
        .frame(height: 24)
    }

    private var stylePanelContent: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(L10n.styleTitle)
                .font(.system(size: 12, weight: .heavy, design: .rounded))
                .foregroundStyle(theme.palette.textPrimary)
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                ForEach(PhotoStylePreset.allCases) { preset in
                    let isSelected = selectedStyle == preset
                    Button {
                        selectedStyle = preset
                    } label: {
                        VStack(spacing: 4) {
                            Image(systemName: preset.sfSymbol)
                                .font(.system(size: 15, weight: .bold))
                                .foregroundStyle(isSelected ? theme.palette.primaryButtonBottom : theme.palette.textTitle)
                            Text(preset.localizedName)
                                .font(.system(size: 10, weight: .bold, design: .rounded))
                                .foregroundStyle(isSelected ? theme.palette.primaryButtonBottom : theme.palette.textPrimary)
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 9)
                        .background(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(theme.palette.cardBgSecondary)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .stroke(
                                    isSelected ? theme.palette.primaryButtonBottom : theme.palette.cardBorder,
                                    lineWidth: isSelected ? 2 : 1
                                )
                        )
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("style.\(preset.rawValue)")
                }
            }
        }
    }

    private func sourceButton(_ symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 18, weight: .bold))
                .foregroundStyle(theme.palette.textTitle)
                .frame(width: 48, height: 48)
                .background(Circle().fill(theme.palette.cardBg))
                .overlay(Circle().stroke(theme.palette.cardBorder, lineWidth: 1))
        }
        .buttonStyle(.plain)
    }

    private func openCamera() {
        if UIImagePickerController.isSourceTypeAvailable(.camera) {
            showCamera = true
        } else {
            cameraMessage = true
        }
    }

    private func adopt(_ photo: ImportedPhoto) {
        originalImage = photo.image
        detectedFaces = []
        hasCompletedFaceScan = false
        isComparingOriginal = false
        draft = ImportDraft(photo: photo)
        resolvePlace()
        scanFacesAndProcess()
    }

    private func adoptCamera(_ image: UIImage, metadata: [String: Any]?) {
        let parsed = metadata.map { EXIFParser.parse(properties: $0) }
        let upright = PhotoImportService.downscaled(PhotoImportService.upright(image), maxDimension: 2400)
        let meta = parsed ?? EXIFParser.PhotoMetadata(
            dateTimeOriginal: Date(),
            latitude: nil,
            longitude: nil,
            orientation: .up
        )
        adopt(ImportedPhoto(image: upright, metadata: meta))
    }

    private func scanFacesAndProcess() {
        guard let source = originalImage else { return }
        let currentSettings = beautySettings
        let currentStyle = selectedStyle
        processingTask?.cancel()
        isProcessing = currentSettings.hasAnyEffect || currentStyle != .original
        processingTask = Task.detached(priority: .userInitiated) {
            let faces = PhotoBeautyEngine.detectLandmarks(in: source)
            let rendered: UIImage
            if currentSettings.hasAnyEffect || currentStyle != .original {
                rendered = PhotoBeautyEngine.process(
                    original: source,
                    settings: currentSettings,
                    style: currentStyle,
                    cachedFaces: faces,
                    previewMaxSide: 1024
                )
            } else {
                rendered = source
            }
            if Task.isCancelled { return }
            await MainActor.run {
                detectedFaces = faces
                hasCompletedFaceScan = true
                draft.image = rendered
                isProcessing = false
            }
        }
    }

    private func scheduleProcessing() {
        guard let source = originalImage else { return }
        let currentSettings = beautySettings
        let currentStyle = selectedStyle
        let faces = detectedFaces
        let faceReady = hasCompletedFaceScan

        processingTask?.cancel()
        if !currentSettings.hasAnyEffect && currentStyle == .original {
            draft.image = source
            isProcessing = false
            return
        }

        isProcessing = true
        processingTask = Task.detached(priority: .userInitiated) {
            // Brief debounce while dragging sliders
            try? await Task.sleep(nanoseconds: 60_000_000)
            if Task.isCancelled { return }
            let resolvedFaces = faceReady ? faces : PhotoBeautyEngine.detectLandmarks(in: source)
            let rendered = PhotoBeautyEngine.process(
                original: source,
                settings: currentSettings,
                style: currentStyle,
                cachedFaces: resolvedFaces,
                previewMaxSide: 1024
            )
            if Task.isCancelled { return }
            await MainActor.run {
                if !faceReady {
                    detectedFaces = resolvedFaces
                    hasCompletedFaceScan = true
                }
                draft.image = rendered
                isProcessing = false
            }
        }
    }

    private func commitFullResolutionAndProceed() {
        guard let source = originalImage else {
            step = .stickers
            return
        }
        if !hasActiveEnhancement {
            draft.image = source
            step = .stickers
            return
        }
        let currentSettings = beautySettings
        let currentStyle = selectedStyle
        let faces = detectedFaces
        processingTask?.cancel()
        isProcessing = true
        processingTask = Task.detached(priority: .userInitiated) {
            let finalImage = PhotoBeautyEngine.process(
                original: source,
                settings: currentSettings,
                style: currentStyle,
                cachedFaces: faces,
                previewMaxSide: nil
            )
            await MainActor.run {
                draft.image = finalImage
                isProcessing = false
                step = .stickers
            }
        }
    }

    private func resolvePlace() {
        guard let latitude = draft.latitude, let longitude = draft.longitude else { return }
        Task {
            let place = await GeocodingService.resolve(latitude: latitude, longitude: longitude)
            draft.prefectureCode = place.prefectureCode ?? draft.prefectureCode
            if draft.city.isEmpty { draft.city = place.city }
            if draft.spotName.isEmpty { draft.spotName = place.spotName }
        }
    }

    private func loadUITestSampleIfNeeded() {
        guard !didLoadUITestSample, originalImage == nil else { return }
        let args = ProcessInfo.processInfo.arguments
        if args.contains("-UITEST_BEAUTY_PORTRAIT"),
           // Portrait with a real outdoor background (sky, treeline) so style checks can see
           // how both the person and the background are drawn.
           let url = Bundle.main.url(forResource: "uitest_portrait_bg", withExtension: "jpg")
               ?? Bundle.main.url(forResource: "uitest_portrait", withExtension: "jpg"),
           let data = try? Data(contentsOf: url),
           let photo = PhotoImportService.makeImportedPhoto(data: data) {
            didLoadUITestSample = true
            adopt(photo)
        } else if args.contains("-UITEST_BEAUTY_LANDSCAPE"),
                  let img = UIImage(named: "demo_tokyo") {
            didLoadUITestSample = true
            let meta = EXIFParser.PhotoMetadata(
                dateTimeOriginal: EXIFDate.parse("2026:12:18 15:00:00"),
                latitude: 35.7101,
                longitude: 139.8107,
                orientation: .up
            )
            adopt(ImportedPhoto(image: PhotoImportService.upright(img), metadata: meta))
        }
    }
}

private extension ImportDraft {
    var placeLine: String {
        let prefecture = prefectureCode.flatMap { PrefectureCatalog.prefecture(code: $0)?.shortName } ?? ""
        if prefecture.isEmpty { return spotName }
        if spotName.isEmpty { return prefecture }
        return "\(prefecture)・\(spotName)"
    }
}

/// Large-format Polaroid preview tailored for the capture screen:
/// slim side/top margins, a modest classic Polaroid bottom strip (no huge empty gap),
/// and aspect-adaptive photo window so portraits and landscapes are both large and uncropped.
private struct CapturePolaroidPreview: View {
    var frameID: String
    var image: UIImage?
    var isProcessing: Bool

    private var paperColor: Color {
        switch frameID {
        case "frame_sakura_washi": return Color(hex: "#FFF4F7")
        case "frame_ticket_kraft": return Color(hex: "#F6E7CF")
        case "frame_cat_ears": return Color(hex: "#FFF9F2")
        default: return Color(hex: "#FFFDF7")
        }
    }

    private var borderColor: Color {
        switch frameID {
        case "frame_sakura_washi": return Color(hex: "#F2B8C9")
        case "frame_ticket_kraft": return Color(hex: "#C99F6D")
        case "frame_cat_ears": return Color(hex: "#EAB48A")
        default: return Color(hex: "#E7CFA9")
        }
    }

    private var accentColor: Color {
        switch frameID {
        case "frame_sakura_washi": return Color(hex: "#F39CB7")
        case "frame_ticket_kraft": return Color(hex: "#C48852")
        case "frame_cat_ears": return Color(hex: "#F09B6B")
        default: return Color(hex: "#A5D6A7")
        }
    }

    private var photoAspect: CGFloat {
        guard let image, image.size.height > 0 else { return 1.0 }
        let raw = image.size.width / image.size.height
        return min(max(raw, 0.5), 1.8)
    }

    var body: some View {
        let sidePad: CGFloat = 7
        let topPad: CGFloat = 7
        let bottomPad: CGFloat = 22

        // The card hugs the photo: the photo window keeps the photo's own aspect ratio,
        // so portrait photos fill the card width with only the slim side margins.
        GeometryReader { geo in
            let aspect = photoAspect
            let maxPhotoW = max(geo.size.width - sidePad * 2, 1)
            let maxPhotoH = max(geo.size.height - topPad - bottomPad - 4, 1)
            let photoW = min(maxPhotoW, maxPhotoH * aspect)
            let photoH = photoW / aspect

            VStack(spacing: 0) {
                ZStack {
                    if let image {
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFill()
                    } else {
                        ToriiIllustration()
                    }
                    if isProcessing {
                        ProgressView()
                            .tint(.white)
                            .padding(10)
                            .background(Circle().fill(Color.black.opacity(0.45)))
                    }
                }
                .frame(width: photoW, height: photoH)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                .padding(.top, topPad)
                .padding(.horizontal, sidePad)

                HStack {
                    Rectangle()
                        .fill(borderColor.opacity(0.45))
                        .frame(height: 1)
                    Image(systemName: frameID == "frame_sakura_washi" ? "camera.macro" : "pawprint.fill")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(accentColor.opacity(0.9))
                }
                .padding(.horizontal, 12)
                .frame(width: photoW + sidePad * 2, height: bottomPad)
            }
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(paperColor)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(borderColor, lineWidth: 1.5)
            )
            .overlay(alignment: .top) {
                RoundedRectangle(cornerRadius: 2, style: .continuous)
                    .fill(accentColor.opacity(0.82))
                    .frame(width: 58, height: 10)
                    .offset(y: -4)
            }
            .shadow(color: Color.black.opacity(0.10), radius: 8, y: 4)
            .padding(.top, 4)
            .frame(width: geo.size.width, height: geo.size.height, alignment: .top)
        }
    }
}
