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
    var presetPrefectureCode: String? = nil
    var presetSpotName: String? = nil
    var onSavedEntry: ((JournalEntry) -> Void)? = nil
    @State private var draft = ImportDraft.blank
    @State private var originalImage: UIImage?
    @State private var detectedFaces: [FaceBeautyLandmarks] = []
    @State private var hasCompletedFaceScan = false
    @State private var beautySettings = BeautySettings.naturalDefault
    @State private var selectedStyle: PhotoStylePreset = .original
    @State private var isComparingOriginal = false
    @State private var isProcessing = false
    @State private var activeTool: CaptureToolTab = .frame
    @State private var processingTask: Task<Void, Never>?
    @State private var didLoadUITestSample = false

    @State private var step: CaptureStep = .frame
    @State private var showLibrary = false
    @StateObject private var camera = LiveCameraController()
    @Environment(\.scenePhase) private var scenePhase
    /// True after the user chooses to shoot again while a photo is shown.
    @State private var wantsLiveCamera = true

    private var showsLiveCamera: Bool {
        wantsLiveCamera && originalImage == nil && step == .frame && !didLoadUITestSample
    }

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
                    EntryEditorView(
                        draft: draft,
                        mode: draft.existingID == nil ? .create : .edit,
                        onSaved: {
                            dismiss()
                        },
                        onSavedEntry: { saved in
                            onSavedEntry?(saved)
                        },
                        onBack: {
                            step = .stickers
                        }
                    )
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
        }
        .onAppear {
            loadUITestSampleIfNeeded()
            camera.updateBeauty(beautySettings)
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
        .onChange(of: beautySettings) { settings in
            camera.updateBeauty(settings)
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
    }

    private var frameStep: some View {
        VStack(spacing: 7) {
            ScreenHeader(title: L10n.captureTitle, trailing: L10n.captureNext) {
                guard draft.image != nil else { return }
                commitFullResolutionAndProceed()
            }
            if let frame = selectedFrame {
                FramedPhoto(frame: frame) {
                    previewWindowContent
                }
                .frame(maxWidth: .infinity)
                .frame(maxHeight: activeTool == .beauty ? 330 : 405)
                .overlay(alignment: .topTrailing) {
                    if showsLiveCamera && camera.canSwitchCamera && camera.status == .running {
                        Button {
                            camera.switchCamera()
                        } label: {
                            Image(systemName: "arrow.triangle.2.circlepath.camera")
                                .font(.system(size: 16, weight: .bold))
                                .foregroundStyle(.white)
                                .frame(width: 38, height: 38)
                                .background(Circle().fill(Color.black.opacity(0.38)))
                        }
                        .buttonStyle(.plain)
                        .padding(14)
                        .accessibilityLabel(L10n.captureSwitchCamera)
                        .accessibilityIdentifier("capture.switchCamera")
                    }
                }
            }
            if originalImage == nil {
                Text(showsLiveCamera ? L10n.captureLiveHint : L10n.captureNeedPhoto)
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .foregroundStyle(theme.palette.textPrimary)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 5)
                    .background(
                        Capsule()
                            .fill(theme.isCustomPhoto ? theme.palette.frostCardFill : theme.palette.cardBg.opacity(0.90))
                    )
                    .overlay(
                        Capsule()
                            .stroke(theme.palette.cardBorder.opacity(0.65), lineWidth: 1)
                    )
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
                    .accessibilityLabel(L10n.captureLibrary)
                Spacer()
                Button {
                    shutterTapped()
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
                            .frame(width: 58, height: 58)
                            .overlay(Circle().stroke(Color.white, lineWidth: 3.5))
                            .shadow(color: theme.palette.primaryButtonShadow.opacity(0.35), radius: 6, y: 3)
                        if !showsLiveCamera && originalImage != nil {
                            Image(systemName: "arrow.counterclockwise")
                                .font(.system(size: 22, weight: .heavy))
                                .foregroundStyle(.white)
                        }
                        if camera.isCapturing {
                            ProgressView().tint(.white)
                        }
                    }
                }
                .buttonStyle(.plain)
                .disabled(camera.isCapturing)
                .accessibilityLabel(!showsLiveCamera && originalImage != nil ? L10n.captureRetake : L10n.captureCamera)
                .accessibilityIdentifier("capture.shutter")
                Spacer()
                // Same width as the album button on the left, so the shutter stays centered
                // after removing the duplicate camera button on the right.
                Color.clear
                    .frame(width: 48, height: 48)
                    .accessibilityHidden(true)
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
                            FramedPhoto(frame: frame) {
                                LinearGradient(
                                    colors: [Color(hex: "#DCEBF5"), Color(hex: "#F7E3D3")],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            }
                            .frame(height: 62)
                            .padding(3)
                            .background(
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .fill(draft.frameID == frame.id ? theme.palette.cardBg : theme.palette.cardBgSecondary)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .stroke(draft.frameID == frame.id ? theme.palette.primaryButtonBottom : theme.palette.cardBorder, lineWidth: draft.frameID == frame.id ? 2.5 : 1)
                            )
                            Text(frame.localizedName)
                                .font(.system(size: 10, weight: .bold, design: .rounded))
                                .foregroundStyle(theme.palette.textSecondary)
                                .lineLimit(1)
                        }
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("capture.frame.\(frame.id)")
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
                            let allZero = beautySettings.smooth <= 0.001
                                && beautySettings.whiten <= 0.001
                                && beautySettings.brighten <= 0.001
                                && beautySettings.slimFace <= 0.001
                                && beautySettings.bigEyes <= 0.001
                            if allZero {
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

    /// Content of the photo window inside the selected frame art.
    @ViewBuilder
    private var previewWindowContent: some View {
        ZStack {
            if let image = displayedImage, !showsLiveCamera {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else if showsLiveCamera {
                switch camera.status {
                case .running:
                    if let live = camera.previewImage {
                        Image(uiImage: live)
                            .resizable()
                            .scaledToFill()
                    } else {
                        CameraFeedView(session: camera.session)
                    }
                case .denied:
                    cameraUnavailableView(message: L10n.captureCameraDenied, showSettings: true)
                case .unavailable:
                    cameraUnavailableView(message: L10n.captureNoCamera, showSettings: false)
                case .idle:
                    Color.black
                    ProgressView().tint(.white)
                }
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
    }

    private func cameraUnavailableView(message: String, showSettings: Bool) -> some View {
        ZStack {
            Color(hex: "#3A332C")
            VStack(spacing: 10) {
                Image(systemName: "camera.fill")
                    .font(.system(size: 30, weight: .bold))
                    .foregroundStyle(Color.white.opacity(0.85))
                Text(message)
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 16)
                Button {
                    showLibrary = true
                } label: {
                    Text(L10n.capturePickFromLibrary)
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
                            .font(.system(size: 12, weight: .bold, design: .rounded))
                            .foregroundStyle(Color.white.opacity(0.9))
                            .underline()
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func shutterTapped() {
        if !showsLiveCamera && originalImage != nil {
            // Back to the live camera to shoot again.
            processingTask?.cancel()
            originalImage = nil
            draft.image = nil
            detectedFaces = []
            hasCompletedFaceScan = false
            isComparingOriginal = false
            isProcessing = false
            wantsLiveCamera = true
            return
        }
        guard showsLiveCamera, camera.status == .running else {
            if camera.status == .idle { camera.start() }
            return
        }
        let chosenFrame = draft.frameID
        camera.capturePhoto { image in
            guard let image else { return }
            let upright = PhotoImportService.downscaled(image, maxDimension: 2400)
            let meta = EXIFParser.PhotoMetadata(
                dateTimeOriginal: Date(),
                latitude: nil,
                longitude: nil,
                orientation: .up
            )
            adopt(ImportedPhoto(image: upright, metadata: meta))
            draft.frameID = chosenFrame
        }
    }

    private func adopt(_ photo: ImportedPhoto) {
        let keptFrame = draft.frameID
        wantsLiveCamera = false
        originalImage = photo.image
        detectedFaces = []
        hasCompletedFaceScan = false
        isComparingOriginal = false
        draft = ImportDraft(photo: photo)
        draft.frameID = keptFrame
        if let presetPrefectureCode, !presetPrefectureCode.isEmpty {
            draft.prefectureCode = presetPrefectureCode
        }
        if let presetSpotName, !presetSpotName.isEmpty {
            draft.spotName = presetSpotName
        }
        resolvePlace()
        scanFacesAndProcess()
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
        let lockedPrefecture = presetPrefectureCode
        let lockedSpot = presetSpotName
        Task {
            let place = await GeocodingService.resolve(latitude: latitude, longitude: longitude)
            if let lockedPrefecture, !lockedPrefecture.isEmpty {
                draft.prefectureCode = lockedPrefecture
            } else {
                draft.prefectureCode = place.prefectureCode ?? draft.prefectureCode
            }
            if draft.city.isEmpty { draft.city = place.city }
            if let lockedSpot, !lockedSpot.isEmpty {
                draft.spotName = lockedSpot
            } else if draft.spotName.isEmpty {
                draft.spotName = place.spotName
            }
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
        return "\(prefecture)\(AppLanguage.placeSeparator)\(spotName)"
    }
}
