import SwiftUI
import UIKit

// MARK: - Spot Detail Sheet (Season Guide, Photo Tips, Map Nav & Nearby)

struct SpotDetailSheet: View {
    @EnvironmentObject private var store: LocalStore
    @EnvironmentObject private var theme: ThemeManager
    @EnvironmentObject private var language: AppLanguage
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL

    @State private var currentSpot: TravelSpot
    var onOpenCheckIn: (TravelSpot) -> Void
    var onOpenLinkedEntry: (UUID) -> Void

    @State private var showMapChooser = false
    @State private var showDayPicker = false
    @State private var toastMessage: String?

    init(
        spot: TravelSpot,
        onOpenCheckIn: @escaping (TravelSpot) -> Void,
        onOpenLinkedEntry: @escaping (UUID) -> Void
    ) {
        _currentSpot = State(initialValue: spot)
        self.onOpenCheckIn = onOpenCheckIn
        self.onOpenLinkedEntry = onOpenLinkedEntry
    }

    private var checkIn: SpotCheckIn? { store.checkIn(for: currentSpot.id) }
    private var linkedEntry: JournalEntry? {
        checkIn?.entryID.flatMap { store.entry(id: $0) }
    }
    private var inWishlist: Bool { store.isSpotInWishlist(currentSpot) }
    private var inItinerary: Bool { store.isSpotInItinerary(currentSpot.id) }
    private var nearbySpots: [TravelSpot] { currentSpot.nearbySpots(limit: 3) }

    private var categoryBadgeColors: (bg: Color, fg: Color) {
        switch currentSpot.category {
        case .classic:
            return (theme.palette.accentPink.opacity(0.20), theme.palette.primaryButtonBottom)
        case .local:
            return (Color(hex: "#3DA8A4").opacity(0.18), Color(hex: "#1E7F7B"))
        }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AppCanvas()
                ScrollView(.vertical, showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 14) {
                        headerCard
                        seasonGuideCard
                        photoTipCard
                        itineraryQuickRow
                        if !nearbySpots.isEmpty {
                            nearbySection
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 10)
                    .padding(.bottom, 24)
                }
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                bottomActionBar
            }
            .overlay(alignment: .top) {
                if let toast = toastMessage {
                    Text(toast)
                        .font(.system(size: 12.5, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(Capsule().fill(theme.palette.primaryButtonBottom.opacity(0.95)))
                        .shadow(color: Color.black.opacity(0.15), radius: 8, y: 3)
                        .padding(.top, 8)
                        .transition(.move(edge: .top).combined(with: .opacity))
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Text(currentSpot.prefecture?.localizedName ?? currentSpot.prefectureCode)
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                        .foregroundStyle(theme.palette.textSecondary)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button(L10n.spotsDone) { dismiss() }
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                        .foregroundStyle(theme.palette.textTitle)
                }
            }
            .confirmationDialog(
                L10n.spotDetailNavigateChoose,
                isPresented: $showMapChooser,
                titleVisibility: .visible
            ) {
                Button(L10n.spotDetailAppleMaps) {
                    if let url = currentSpot.appleMapsURL {
                        openURL(url)
                    }
                }
                Button(L10n.spotDetailGoogleMaps) {
                    if let url = currentSpot.googleMapsURL {
                        openURL(url)
                    }
                }
                Button(L10n.commonCancel, role: .cancel) {}
            }
            .confirmationDialog(
                L10n.spotDetailPickDayTitle,
                isPresented: $showDayPicker,
                titleVisibility: .visible
            ) {
                ForEach(store.itinerary.days) { day in
                    Button(L10n.planDayLabel(day.dayIndex)) {
                        store.addSpotToItinerary(currentSpot, dayIndex: day.dayIndex)
                        showToast(L10n.spotDetailAddedDayToast(day.dayIndex))
                    }
                }
                Button(L10n.commonCancel, role: .cancel) {}
            }
        }
    }

    // MARK: - 1. Compact Header Card

    private var headerCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            heroPhotoBanner

            VStack(alignment: .leading, spacing: 6) {
                Text(currentSpot.localizedName)
                    .font(.system(size: 19, weight: .heavy, design: .rounded))
                    .foregroundStyle(theme.palette.textTitle)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)

                HStack(spacing: 6) {
                    if let pref = currentSpot.prefecture {
                        Label {
                            Text("\(pref.localizedName) · \(currentSpot.regionGroup.localizedTitle)")
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                        } icon: {
                            Image(systemName: "mappin.and.ellipse")
                        }
                        .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                        .foregroundStyle(theme.palette.textSecondary)
                    }
                }

                HStack(spacing: 6) {
                    Text(currentSpot.category == .classic ? L10n.spotsBadgeClassic : L10n.spotsBadgeLocal)
                        .font(.system(size: 10.5, weight: .heavy, design: .rounded))
                        .foregroundStyle(categoryBadgeColors.fg)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3.5)
                        .background(Capsule().fill(categoryBadgeColors.bg))

                    if checkIn != nil {
                        HStack(spacing: 3) {
                            Image(systemName: "checkmark.seal.fill")
                                .font(.system(size: 10))
                            Text(L10n.spotDetailCheckedBadge)
                                .font(.system(size: 10.5, weight: .heavy, design: .rounded))
                        }
                        .foregroundStyle(Color(hex: "#1E8A63"))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3.5)
                        .background(Capsule().fill(Color(hex: "#2BB888").opacity(0.16)))
                    }
                }
            }
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(theme.palette.cardBg)
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .stroke(theme.palette.cardBorder.opacity(0.85), lineWidth: 1.2)
                )
        )
    }

    @ViewBuilder
    private var heroPhotoBanner: some View {
        let userPhoto: UIImage? = linkedEntry.flatMap { SpotPhotoLoader.userThumbnail(for: $0, store: store, maxPixelSize: 1200) }
        let scenicPhoto: UIImage? = SpotPhotoLoader.scenicPhoto(for: currentSpot.id)
        let displayPhoto = userPhoto ?? scenicPhoto

        ZStack(alignment: .bottomTrailing) {
            if let displayPhoto {
                let imageView = Image(uiImage: displayPhoto)
                    .resizable()
                    .scaledToFill()
                    .interpolation(.high)
                    .frame(maxWidth: .infinity)
                    .frame(height: 152)
                    .clipped()
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .stroke(Color.white.opacity(0.9), lineWidth: 1.6)
                    )

                if let entry = linkedEntry, userPhoto != nil {
                    Button {
                        dismiss()
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                            onOpenLinkedEntry(entry.id)
                        }
                    } label: {
                        imageView
                            .overlay(alignment: .topLeading) {
                                HStack(spacing: 4) {
                                    Image(systemName: "camera.fill")
                                        .font(.system(size: 10, weight: .bold))
                                    Text(L10n.spotDetailCheckedBadge)
                                        .font(.system(size: 10.5, weight: .heavy, design: .rounded))
                                }
                                .foregroundStyle(.white)
                                .padding(.horizontal, 9)
                                .padding(.vertical, 4)
                                .background(
                                    Capsule().fill(
                                        LinearGradient(
                                            colors: [theme.palette.primaryButtonTop, theme.palette.primaryButtonBottom],
                                            startPoint: .topLeading,
                                            endPoint: .bottomTrailing
                                        )
                                    )
                                )
                                .padding(10)
                            }
                    }
                    .buttonStyle(.plain)
                } else {
                    imageView
                }
            } else {
                let leadSeason = currentSpot.seasons.first ?? .allYear
                ZStack {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(leadSeason.softBackground)
                        .frame(maxWidth: .infinity)
                        .frame(height: 112)
                    Text(leadSeason.emoji)
                        .font(.system(size: 36))
                }
            }

            if let checkIn {
                VermilionCatHankoStamp(date: checkIn.checkedAt, size: 62, overPhoto: true)
                    .padding(10)
                    .allowsHitTesting(false)
            }
        }
    }
    // MARK: - 2. Season & Best Months Card

    private var seasonGuideCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "calendar.badge.clock")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(theme.palette.primaryButtonBottom)
                Text(L10n.spotDetailSeasonTitle)
                    .font(.system(size: 14, weight: .heavy, design: .rounded))
                    .foregroundStyle(theme.palette.textTitle)
                Spacer(minLength: 4)

                if currentSpot.isCurrentlyInBestSeason {
                    HStack(spacing: 4) {
                        Text("✨")
                            .font(.system(size: 11))
                        Text(L10n.spotDetailInSeasonNow)
                            .font(.system(size: 11, weight: .heavy, design: .rounded))
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                    }
                    .foregroundStyle(Color(hex: "#9A5400"))
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .background(
                        Capsule()
                            .fill(
                                LinearGradient(
                                    colors: [Color(hex: "#FFE78A"), Color(hex: "#FFCC66")],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                    )
                    .overlay(
                        Capsule().stroke(Color(hex: "#E8A328").opacity(0.5), lineWidth: 0.9)
                    )
                }
            }

            HStack(spacing: 6) {
                ForEach(currentSpot.seasons) { season in
                    Text(season.pillTitle)
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .foregroundStyle(season.tintColor)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4.5)
                        .background(Capsule().fill(season.softBackground))
                }
                Spacer(minLength: 0)
            }

            Text(currentSpot.localizedBestTime)
                .font(.system(size: 14, weight: .bold, design: .rounded))
                .foregroundStyle(theme.palette.textPrimary)
                .fixedSize(horizontal: false, vertical: true)

            // Compact 12-month visual strip
            HStack(spacing: 3) {
                let currentMonth = Calendar.current.component(.month, from: Date())
                ForEach(1...12, id: \.self) { month in
                    let active = currentSpot.bestMonths.contains(month)
                    let isNow = month == currentMonth
                    VStack(spacing: 2) {
                        Text("\(month)")
                            .font(.system(size: 9.5, weight: active ? .heavy : .medium, design: .rounded))
                            .foregroundStyle(
                                active
                                    ? .white
                                    : theme.palette.textSecondary.opacity(0.65)
                            )
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 4)
                            .background(
                                RoundedRectangle(cornerRadius: 6, style: .continuous)
                                    .fill(
                                        active
                                            ? theme.palette.primaryButtonBottom
                                            : theme.palette.cardBgSecondary.opacity(0.75)
                                    )
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 6, style: .continuous)
                                    .stroke(isNow ? Color(hex: "#F2A900") : Color.clear, lineWidth: 1.5)
                            )
                    }
                }
            }
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(theme.palette.cardBg)
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .stroke(theme.palette.cardBorder.opacity(0.85), lineWidth: 1.2)
                )
        )
    }

    // MARK: - 3. Photo Tip Sticky-Note Card

    private var photoTipCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 7) {
                Image(systemName: "camera.aperture")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(Color(hex: "#D96A2B"))
                Text(L10n.spotDetailPhotoTipTitle)
                    .font(.system(size: 14, weight: .heavy, design: .rounded))
                    .foregroundStyle(theme.palette.textTitle)
            }

            Text(currentSpot.localizedPhotoTip)
                .font(.system(size: 13.5, weight: .semibold, design: .rounded))
                .foregroundStyle(theme.palette.textPrimary)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)

            if currentSpot.localizedTip != currentSpot.localizedPhotoTip {
                Divider().opacity(0.35)
                HStack(alignment: .top, spacing: 6) {
                    Text("💡")
                        .font(.system(size: 12))
                    Text(currentSpot.localizedTip)
                        .font(.system(size: 12.5, weight: .medium, design: .rounded))
                        .foregroundStyle(theme.palette.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(
                    theme.palette.isDark
                        ? Color(hex: "#332E24")
                        : Color(hex: "#FFF9E8")
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .stroke(
                            theme.palette.isDark
                                ? Color(hex: "#6B5B38").opacity(0.7)
                                : Color(hex: "#F2D58F"),
                            lineWidth: 1.2
                        )
                )
        )
    }

    // MARK: - 4. Add to Itinerary Row

    private var itineraryQuickRow: some View {
        Button {
            showDayPicker = true
        } label: {
            HStack(spacing: 10) {
                Image(systemName: inItinerary ? "calendar.badge.checkmark" : "calendar.badge.plus")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(theme.palette.primaryButtonBottom)
                Text(inItinerary ? L10n.spotDetailInItinerary : L10n.spotDetailAddItinerary)
                    .font(.system(size: 13.5, weight: .bold, design: .rounded))
                    .foregroundStyle(theme.palette.textPrimary)
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 11.5, weight: .bold))
                    .foregroundStyle(theme.palette.textSecondary)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .background(
                RoundedRectangle(cornerRadius: 15, style: .continuous)
                    .fill(theme.palette.cardBg)
                    .overlay(
                        RoundedRectangle(cornerRadius: 15, style: .continuous)
                            .stroke(theme.palette.cardBorder.opacity(0.8), lineWidth: 1)
                    )
            )
        }
        .buttonStyle(.plain)
    }

    // MARK: - 5. Nearby Same-Prefecture Spots (Horizontal Scroll, Compact)

    private var nearbySection: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 6) {
                Image(systemName: "signpost.right.fill")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(Color(hex: "#2BB888"))
                Text(L10n.spotDetailNearbyTitle)
                    .font(.system(size: 14, weight: .heavy, design: .rounded))
                    .foregroundStyle(theme.palette.textTitle)
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(nearbySpots) { spot in
                        Button {
                            withAnimation(.easeInOut(duration: 0.2)) {
                                currentSpot = spot
                            }
                        } label: {
                            VStack(alignment: .leading, spacing: 6) {
                                HStack(spacing: 5) {
                                    Text(spot.seasons.first?.emoji ?? "✨")
                                        .font(.system(size: 13))
                                    Text(spot.localizedName)
                                        .font(.system(size: 13.5, weight: .heavy, design: .rounded))
                                        .foregroundStyle(theme.palette.textPrimary)
                                        .lineLimit(1)
                                }
                                Text(spot.localizedBestTime)
                                    .font(.system(size: 11, weight: .bold, design: .rounded))
                                    .foregroundStyle(theme.palette.primaryButtonBottom)
                                    .lineLimit(1)
                                Text(spot.localizedTip)
                                    .font(.system(size: 11.5, weight: .medium, design: .rounded))
                                    .foregroundStyle(theme.palette.textSecondary)
                                    .lineLimit(2)
                                    .multilineTextAlignment(.leading)
                            }
                            .padding(12)
                            .frame(width: 186, alignment: .leading)
                            .background(
                                RoundedRectangle(cornerRadius: 15, style: .continuous)
                                    .fill(theme.palette.cardBg)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 15, style: .continuous)
                                            .stroke(theme.palette.cardBorder.opacity(0.85), lineWidth: 1)
                                    )
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.vertical, 2)
            }
        }
    }

    // MARK: - 6. Sticky Bottom Action Bar (Thumb-Friendly, Single-Line)

    private var bottomActionBar: some View {
        HStack(spacing: 9) {
            Button {
                showMapChooser = true
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "location.fill")
                        .font(.system(size: 12.5, weight: .bold))
                    Text(L10n.spotDetailNavigate)
                        .font(.system(size: 12.5, weight: .heavy, design: .rounded))
                        .lineLimit(1)
                        .minimumScaleFactor(0.78)
                }
                .foregroundStyle(Color(hex: "#1E7F7B"))
                .frame(maxWidth: .infinity)
                .frame(height: 44)
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(Color(hex: "#3DA8A4").opacity(0.16))
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .stroke(Color(hex: "#3DA8A4").opacity(0.4), lineWidth: 1)
                        )
                )
            }
            .buttonStyle(.plain)

            Button {
                store.toggleSpotWishlist(currentSpot)
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: inWishlist ? "heart.fill" : "heart")
                        .font(.system(size: 12.5, weight: .bold))
                    Text(inWishlist ? L10n.spotsBtnInWishlist : L10n.spotsBtnAddWishlist)
                        .font(.system(size: 12.5, weight: .heavy, design: .rounded))
                        .lineLimit(1)
                        .minimumScaleFactor(0.78)
                }
                .foregroundStyle(inWishlist ? theme.palette.primaryButtonBottom : theme.palette.textPrimary)
                .frame(maxWidth: .infinity)
                .frame(height: 44)
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(inWishlist ? theme.palette.accentPink.opacity(0.22) : theme.palette.cardBgSecondary)
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .stroke(
                                    inWishlist ? theme.palette.primaryButtonBottom.opacity(0.45) : theme.palette.cardBorder.opacity(0.7),
                                    lineWidth: 1
                                )
                        )
                )
            }
            .buttonStyle(.plain)

            Button {
                let target = currentSpot
                dismiss()
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                    onOpenCheckIn(target)
                }
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: checkIn != nil ? "photo.on.rectangle.angled" : "camera.fill")
                        .font(.system(size: 12.5, weight: .bold))
                    Text(checkIn != nil ? L10n.spotsBtnCheckedManage : L10n.spotsBtnCheckIn)
                        .font(.system(size: 12.5, weight: .heavy, design: .rounded))
                        .lineLimit(1)
                        .minimumScaleFactor(0.78)
                }
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .frame(height: 44)
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [theme.palette.primaryButtonTop, theme.palette.primaryButtonBottom],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                )
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 14)
        .padding(.top, 10)
        .padding(.bottom, 10)
        .background(
            theme.palette.cardBg
                .opacity(0.96)
                .ignoresSafeArea(edges: .bottom)
        )
        .overlay(alignment: .top) {
            Divider().opacity(0.45)
        }
    }

    private func showToast(_ text: String) {
        withAnimation(.easeOut(duration: 0.2)) {
            toastMessage = text
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) {
            withAnimation(.easeIn(duration: 0.25)) {
                toastMessage = nil
            }
        }
    }
}
