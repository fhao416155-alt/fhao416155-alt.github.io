import SwiftUI
import UIKit

// MARK: - Journal Travel Itinerary Planner (1–5 Days)

struct ItineraryPlannerView: View {
    @EnvironmentObject private var store: LocalStore
    @EnvironmentObject private var theme: ThemeManager
    @EnvironmentObject private var language: AppLanguage
    @Environment(\.dismiss) private var dismiss

    @State private var selectedDayIndex: Int = 1
    @State private var titleDraft: String = ""
    @State private var showImportWishlist = false
    @State private var showAddStop = false
    @State private var showExportSheet = false
    @State private var editingNoteStop: ItineraryStop?
    @State private var noteDraft: String = ""

    private var days: [ItineraryDay] {
        store.itinerary.days
    }

    private var currentDay: ItineraryDay? {
        days.first(where: { $0.dayIndex == selectedDayIndex }) ?? days.first
    }

    private var totalStopsCount: Int {
        days.reduce(0) { $0 + $1.stops.count }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AppCanvas()
                VStack(spacing: 0) {
                    ScrollView(.vertical, showsIndicators: false) {
                        VStack(alignment: .leading, spacing: 14) {
                            tripTitleBar
                            dayCapsuleSwitcher
                            dayStopsSection
                        }
                        .padding(.horizontal, 16)
                        .padding(.top, 10)
                        .padding(.bottom, 24)
                    }
                }
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                bottomActionDock
            }
            .navigationTitle(L10n.planTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(L10n.spotsDone) { dismiss() }
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                        .foregroundStyle(theme.palette.textTitle)
                }
            }
            .onAppear {
                titleDraft = store.itinerary.title
                if let first = days.first, !days.contains(where: { $0.dayIndex == selectedDayIndex }) {
                    selectedDayIndex = first.dayIndex
                }
            }
            .sheet(isPresented: $showImportWishlist) {
                ItineraryWishlistImportSheet(dayIndex: selectedDayIndex)
                    .environmentObject(store)
                    .environmentObject(theme)
                    .environmentObject(language)
            }
            .sheet(isPresented: $showAddStop) {
                ItineraryAddStopSheet(dayIndex: selectedDayIndex)
                    .environmentObject(store)
                    .environmentObject(theme)
                    .environmentObject(language)
            }
            .sheet(isPresented: $showExportSheet) {
                ItineraryExportSheet(
                    tripTitle: titleDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                        ? L10n.planDefaultTripTitle
                        : titleDraft,
                    days: days
                )
                .environmentObject(theme)
                .environmentObject(language)
            }
            .alert(L10n.planEditNote, isPresented: Binding(
                get: { editingNoteStop != nil },
                set: { if !$0 { editingNoteStop = nil } }
            )) {
                TextField(L10n.planNotePlaceholder, text: $noteDraft)
                Button(L10n.commonCancel, role: .cancel) { editingNoteStop = nil }
                Button(L10n.commonSave) {
                    if let stop = editingNoteStop {
                        store.updateItineraryStopNote(
                            stopID: stop.id,
                            inDayIndex: selectedDayIndex,
                            note: noteDraft.trimmingCharacters(in: .whitespacesAndNewlines)
                        )
                    }
                    editingNoteStop = nil
                }
            }
        }
    }

    // MARK: - Trip Title Input Pill

    private var tripTitleBar: some View {
        HStack(spacing: 9) {
            Image(systemName: "pencil.and.outline")
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(theme.palette.primaryButtonBottom)
            TextField(L10n.planTripTitlePlaceholder, text: $titleDraft)
                .font(.system(size: 15, weight: .bold, design: .rounded))
                .foregroundStyle(theme.palette.textPrimary)
                .onChange(of: titleDraft) { newVal in
                    store.updateItineraryTitle(newVal)
                }
            if !titleDraft.isEmpty {
                Button {
                    titleDraft = ""
                    store.updateItineraryTitle("")
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 14))
                        .foregroundStyle(theme.palette.textSecondary)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .background(
            RoundedRectangle(cornerRadius: 15, style: .continuous)
                .fill(theme.palette.cardBg)
                .overlay(
                    RoundedRectangle(cornerRadius: 15, style: .continuous)
                        .stroke(theme.palette.cardBorder.opacity(0.85), lineWidth: 1.1)
                )
        )
    }

    // MARK: - Day Capsule Switcher (Day 1 / Day 2 / Day 3 ... up to 5)

    private var dayCapsuleSwitcher: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(days) { day in
                    let active = day.dayIndex == selectedDayIndex
                    Button {
                        withAnimation(.easeInOut(duration: 0.16)) {
                            selectedDayIndex = day.dayIndex
                        }
                    } label: {
                        HStack(spacing: 5) {
                            Text(L10n.planDayLabel(day.dayIndex))
                                .font(.system(size: 13, weight: .heavy, design: .rounded))
                            if !day.stops.isEmpty {
                                Text("\(day.stops.count)")
                                    .font(.system(size: 10.5, weight: .heavy, design: .rounded))
                                    .foregroundStyle(active ? theme.palette.primaryButtonBottom : .white)
                                    .padding(.horizontal, 5.5)
                                    .padding(.vertical, 1.5)
                                    .background(
                                        Capsule().fill(active ? Color.white : theme.palette.primaryButtonBottom.opacity(0.75))
                                    )
                            }
                        }
                        .foregroundStyle(active ? .white : theme.palette.textPrimary)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8.5)
                        .background(
                            Capsule().fill(
                                active
                                    ? LinearGradient(
                                        colors: [theme.palette.primaryButtonTop, theme.palette.primaryButtonBottom],
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    )
                                    : LinearGradient(
                                        colors: [theme.palette.cardBg, theme.palette.cardBg],
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    )
                            )
                        )
                        .overlay(
                            Capsule().stroke(
                                active ? Color.clear : theme.palette.cardBorder.opacity(0.8),
                                lineWidth: 1
                            )
                        )
                    }
                    .buttonStyle(.plain)
                }

                if days.count < 5 {
                    Button {
                        store.addItineraryDay()
                        if let last = store.itinerary.days.last {
                            selectedDayIndex = last.dayIndex
                        }
                    } label: {
                        Text(L10n.planAddDay)
                            .font(.system(size: 12.5, weight: .bold, design: .rounded))
                            .foregroundStyle(theme.palette.primaryButtonBottom)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8.5)
                            .background(
                                Capsule()
                                    .fill(theme.palette.accentPink.opacity(0.14))
                                    .overlay(
                                        Capsule().stroke(theme.palette.primaryButtonBottom.opacity(0.35), style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
                                    )
                            )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.vertical, 2)
        }
    }

    // MARK: - Selected Day Stop Cards

    @ViewBuilder
    private var dayStopsSection: some View {
        if let day = currentDay, !day.stops.isEmpty {
            VStack(spacing: 10) {
                ForEach(Array(day.stops.enumerated()), id: \.element.id) { index, stop in
                    stopCard(stop, index: index, total: day.stops.count)
                }
            }
        } else {
            VStack(spacing: 12) {
                Image("sticker_cat_travel")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 68, height: 68)
                    .opacity(0.9)
                Text(L10n.planEmptyDay)
                    .font(.system(size: 13.5, weight: .semibold, design: .rounded))
                    .foregroundStyle(theme.palette.textSecondary)
                    .multilineTextAlignment(.center)
                    .lineSpacing(4)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 36)
            .padding(.horizontal, 20)
            .background(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(theme.palette.cardBg.opacity(0.92))
                    .overlay(
                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                            .stroke(theme.palette.cardBorder.opacity(0.75), lineWidth: 1)
                    )
            )
        }
    }

    private func stopCard(_ stop: ItineraryStop, index: Int, total: Int) -> some View {
        let prefName = stop.prefectureCode.flatMap { PrefectureCatalog.prefecture(code: $0)?.localizedName }
        return HStack(alignment: .top, spacing: 11) {
            // Order number circle
            Text("\(index + 1)")
                .font(.system(size: 13, weight: .heavy, design: .rounded))
                .foregroundStyle(.white)
                .frame(width: 28, height: 28)
                .background(
                    Circle().fill(dayAccentColor(selectedDayIndex))
                )
                .padding(.top, 2)

            VStack(alignment: .leading, spacing: 4) {
                Text(stop.title)
                    .font(.system(size: 15.5, weight: .heavy, design: .rounded))
                    .foregroundStyle(theme.palette.textTitle)
                    .lineLimit(2)

                if prefName != nil || !stop.bestTimeHint.isEmpty {
                    HStack(spacing: 6) {
                        if let prefName {
                            Text(prefName)
                                .font(.system(size: 11, weight: .bold, design: .rounded))
                                .foregroundStyle(dayAccentColor(selectedDayIndex))
                                .padding(.horizontal, 7)
                                .padding(.vertical, 2.5)
                                .background(Capsule().fill(dayAccentColor(selectedDayIndex).opacity(0.14)))
                        }
                        if !stop.bestTimeHint.isEmpty {
                            Text(stop.bestTimeHint)
                                .font(.system(size: 11, weight: .medium, design: .rounded))
                                .foregroundStyle(theme.palette.textSecondary)
                                .lineLimit(1)
                        }
                    }
                }

                if !stop.note.isEmpty {
                    Text("📝 \(stop.note)")
                        .font(.system(size: 12, weight: .medium, design: .rounded))
                        .foregroundStyle(theme.palette.textPrimary.opacity(0.85))
                        .padding(.horizontal, 9)
                        .padding(.vertical, 5)
                        .background(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(theme.palette.cardBgSecondary.opacity(0.8))
                        )
                        .padding(.top, 2)
                }
            }

            Spacer(minLength: 4)

            // Clean overflow menu (never crams 5 icons on one row)
            Menu {
                if index > 0 {
                    Button {
                        store.reorderItineraryStop(stopID: stop.id, inDayIndex: selectedDayIndex, direction: -1)
                    } label: {
                        Label(L10n.planMoveUp, systemImage: "arrow.up")
                    }
                }
                if index < total - 1 {
                    Button {
                        store.reorderItineraryStop(stopID: stop.id, inDayIndex: selectedDayIndex, direction: 1)
                    } label: {
                        Label(L10n.planMoveDown, systemImage: "arrow.down")
                    }
                }
                Menu(L10n.planMoveToDay) {
                    ForEach(days.filter { $0.dayIndex != selectedDayIndex }) { targetDay in
                        Button(L10n.planDayLabel(targetDay.dayIndex)) {
                            store.moveItineraryStop(
                                stopID: stop.id,
                                fromDayIndex: selectedDayIndex,
                                toDayIndex: targetDay.dayIndex
                            )
                        }
                    }
                }
                Button {
                    noteDraft = stop.note
                    editingNoteStop = stop
                } label: {
                    Label(L10n.planEditNote, systemImage: "pencil")
                }
                Divider()
                Button(role: .destructive) {
                    store.removeItineraryStop(stopID: stop.id, fromDayIndex: selectedDayIndex)
                } label: {
                    Label(L10n.planDeleteStop, systemImage: "trash")
                }
            } label: {
                Image(systemName: "ellipsis.circle.fill")
                    .font(.system(size: 22))
                    .foregroundStyle(theme.palette.textSecondary.opacity(0.8))
                    .frame(width: 34, height: 34)
            }
        }
        .padding(13)
        .background(
            RoundedRectangle(cornerRadius: 17, style: .continuous)
                .fill(theme.palette.cardBg)
                .overlay(
                    RoundedRectangle(cornerRadius: 17, style: .continuous)
                        .stroke(theme.palette.cardBorder.opacity(0.85), lineWidth: 1.1)
                )
        )
    }

    // MARK: - Sticky Bottom Action Dock

    private var bottomActionDock: some View {
        VStack(spacing: 8) {
            HStack(spacing: 9) {
                Button {
                    showImportWishlist = true
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "heart.text.square.fill")
                            .font(.system(size: 13, weight: .bold))
                        Text(L10n.planImportWishlist)
                            .font(.system(size: 12.5, weight: .bold, design: .rounded))
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                    .foregroundStyle(theme.palette.primaryButtonBottom)
                    .frame(maxWidth: .infinity)
                    .frame(height: 40)
                    .background(
                        RoundedRectangle(cornerRadius: 13, style: .continuous)
                            .fill(theme.palette.accentPink.opacity(0.16))
                            .overlay(
                                RoundedRectangle(cornerRadius: 13, style: .continuous)
                                    .stroke(theme.palette.primaryButtonBottom.opacity(0.35), lineWidth: 1)
                            )
                    )
                }
                .buttonStyle(.plain)

                Button {
                    showAddStop = true
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "plus.circle.fill")
                            .font(.system(size: 13, weight: .bold))
                        Text(L10n.planAddSpot)
                            .font(.system(size: 12.5, weight: .bold, design: .rounded))
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                    .foregroundStyle(theme.palette.textPrimary)
                    .frame(maxWidth: .infinity)
                    .frame(height: 40)
                    .background(
                        RoundedRectangle(cornerRadius: 13, style: .continuous)
                            .fill(theme.palette.cardBgSecondary)
                            .overlay(
                                RoundedRectangle(cornerRadius: 13, style: .continuous)
                                    .stroke(theme.palette.cardBorder.opacity(0.75), lineWidth: 1)
                            )
                    )
                }
                .buttonStyle(.plain)
            }

            Button {
                showExportSheet = true
            } label: {
                HStack(spacing: 7) {
                    Image(systemName: "sparkles.rectangle.stack.fill")
                        .font(.system(size: 14, weight: .bold))
                    Text(L10n.planExportCard)
                        .font(.system(size: 14.5, weight: .heavy, design: .rounded))
                }
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .frame(height: 46)
                .background(
                    RoundedRectangle(cornerRadius: 15, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [theme.palette.primaryButtonTop, theme.palette.primaryButtonBottom],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .opacity(totalStopsCount > 0 ? 1.0 : 0.45)
                )
            }
            .buttonStyle(.plain)
            .disabled(totalStopsCount == 0)
        }
        .padding(.horizontal, 16)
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

    private func dayAccentColor(_ dayIndex: Int) -> Color {
        switch dayIndex {
        case 1: return Color(hex: "#EC6B99")
        case 2: return Color(hex: "#45A5D5")
        case 3: return Color(hex: "#39A984")
        case 4: return Color(hex: "#E58B3B")
        default: return Color(hex: "#8E6CE0")
        }
    }
}

// MARK: - Import From Wishlist Multi-Select Sheet

private struct ItineraryWishlistImportSheet: View {
    @EnvironmentObject private var store: LocalStore
    @EnvironmentObject private var theme: ThemeManager
    @Environment(\.dismiss) private var dismiss

    var dayIndex: Int
    @State private var selectedIDs: Set<UUID> = []

    var body: some View {
        NavigationStack {
            ZStack {
                AppCanvas()
                if store.wishlist.isEmpty {
                    Text(L10n.planImportEmpty)
                        .font(.system(size: 14, weight: .semibold, design: .rounded))
                        .foregroundStyle(theme.palette.textSecondary)
                        .multilineTextAlignment(.center)
                        .padding(32)
                } else {
                    ScrollView {
                        VStack(spacing: 10) {
                            ForEach(store.wishlist) { item in
                                let picked = selectedIDs.contains(item.id)
                                let pref = PrefectureCatalog.prefecture(code: item.prefectureCode)?.localizedName ?? item.prefectureCode
                                Button {
                                    if picked { selectedIDs.remove(item.id) } else { selectedIDs.insert(item.id) }
                                } label: {
                                    HStack(spacing: 12) {
                                        Image(systemName: picked ? "checkmark.circle.fill" : "circle")
                                            .font(.system(size: 20, weight: .bold))
                                            .foregroundStyle(picked ? theme.palette.primaryButtonBottom : theme.palette.textSecondary)
                                        VStack(alignment: .leading, spacing: 3) {
                                            Text(item.spotName.isEmpty ? pref : item.spotName)
                                                .font(.system(size: 15, weight: .bold, design: .rounded))
                                                .foregroundStyle(theme.palette.textTitle)
                                            Text(pref)
                                                .font(.system(size: 12, weight: .medium, design: .rounded))
                                                .foregroundStyle(theme.palette.textSecondary)
                                        }
                                        Spacer()
                                    }
                                    .padding(13)
                                    .background(
                                        RoundedRectangle(cornerRadius: 15, style: .continuous)
                                            .fill(theme.palette.cardBg)
                                            .overlay(
                                                RoundedRectangle(cornerRadius: 15, style: .continuous)
                                                    .stroke(picked ? theme.palette.primaryButtonBottom : theme.palette.cardBorder.opacity(0.8), lineWidth: picked ? 1.5 : 1)
                                            )
                                    )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(16)
                    }
                }
            }
            .navigationTitle(L10n.planImportTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L10n.commonCancel) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(L10n.planImportConfirm(selectedIDs.count, dayIndex)) {
                        let items = store.wishlist.filter { selectedIDs.contains($0.id) }
                        store.importWishlistItemsToItinerary(items, dayIndex: dayIndex)
                        dismiss()
                    }
                    .disabled(selectedIDs.isEmpty)
                    .font(.system(size: 13.5, weight: .bold, design: .rounded))
                }
            }
        }
    }
}

// MARK: - Add Stop Sheet (Catalog Search or Custom Input)

private struct ItineraryAddStopSheet: View {
    @EnvironmentObject private var store: LocalStore
    @EnvironmentObject private var theme: ThemeManager
    @Environment(\.dismiss) private var dismiss

    var dayIndex: Int
    @State private var mode = 0 // 0 = catalog, 1 = custom
    @State private var searchText = ""
    @State private var customName = ""
    @State private var customPref = "JP-13"
    @State private var customNote = ""

    private var filteredCatalog: [TravelSpot] {
        let trimmed = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            return Array(SpotCatalog.all.prefix(40))
        }
        return SpotCatalog.all.filter { $0.matchesQuery(trimmed) }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AppCanvas()
                VStack(spacing: 12) {
                    Picker("", selection: $mode) {
                        Text(L10n.planCatalogTab).tag(0)
                        Text(L10n.planCustomTab).tag(1)
                    }
                    .pickerStyle(.segmented)
                    .padding(.horizontal, 16)
                    .padding(.top, 8)

                    if mode == 0 {
                        catalogPickerBody
                    } else {
                        customInputBody
                    }
                }
            }
            .navigationTitle(L10n.planAddSpotTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L10n.commonCancel) { dismiss() }
                }
            }
        }
    }

    private var catalogPickerBody: some View {
        VStack(spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(theme.palette.textSecondary)
                TextField(L10n.planSearchSpot, text: $searchText)
                    .font(.system(size: 14, weight: .medium, design: .rounded))
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .fill(theme.palette.cardBg)
            )
            .padding(.horizontal, 16)

            ScrollView {
                LazyVStack(spacing: 9) {
                    ForEach(filteredCatalog) { spot in
                        Button {
                            store.addSpotToItinerary(spot, dayIndex: dayIndex)
                            dismiss()
                        } label: {
                            HStack(spacing: 10) {
                                Text(spot.seasons.first?.emoji ?? "✨")
                                    .font(.system(size: 20))
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(spot.localizedName)
                                        .font(.system(size: 14.5, weight: .bold, design: .rounded))
                                        .foregroundStyle(theme.palette.textTitle)
                                        .lineLimit(1)
                                    Text("\(spot.prefecture?.localizedName ?? spot.prefectureCode) · \(spot.localizedBestTime)")
                                        .font(.system(size: 11.5, weight: .medium, design: .rounded))
                                        .foregroundStyle(theme.palette.textSecondary)
                                        .lineLimit(1)
                                }
                                Spacer()
                                Image(systemName: "plus.circle.fill")
                                    .font(.system(size: 20))
                                    .foregroundStyle(theme.palette.primaryButtonBottom)
                            }
                            .padding(12)
                            .background(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .fill(theme.palette.cardBg)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 20)
            }
        }
    }

    private var customInputBody: some View {
        Form {
            Section {
                TextField(L10n.planCustomName, text: $customName)
                Picker(L10n.editorPrefecture, selection: $customPref) {
                    ForEach(PrefectureCatalog.all) { pref in
                        Text(pref.localizedName).tag(pref.code)
                    }
                }
                TextField(L10n.planNotePlaceholder, text: $customNote)
            }
            Section {
                Button {
                    let trimmed = customName.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !trimmed.isEmpty else { return }
                    let stop = ItineraryStop(
                        spotID: nil,
                        prefectureCode: customPref,
                        title: trimmed,
                        note: customNote.trimmingCharacters(in: .whitespacesAndNewlines),
                        bestTimeHint: ""
                    )
                    store.addItineraryStop(stop, toDayIndex: dayIndex)
                    dismiss()
                } label: {
                    Text(L10n.commonAdd)
                        .font(.system(size: 15, weight: .heavy, design: .rounded))
                        .frame(maxWidth: .infinity)
                        .foregroundStyle(theme.palette.primaryButtonBottom)
                }
                .disabled(customName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .scrollContentBackground(.hidden)
    }
}

// MARK: - 3:4 High-Res Export Sheet & Journal Card Canvas

private struct ItineraryExportSheet: View {
    @EnvironmentObject private var theme: ThemeManager
    @Environment(\.dismiss) private var dismiss

    var tripTitle: String
    var days: [ItineraryDay]

    @State private var renderedImage: UIImage?
    @State private var saveToast: String?
    @State private var showShareSheet = false

    private var nonEmptyDays: [ItineraryDay] {
        days.filter { !$0.stops.isEmpty }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AppCanvas()
                VStack(spacing: 14) {
                    Spacer(minLength: 4)

                    // Live preview of the exact 3:4 card
                    ItineraryCardCanvas(
                        tripTitle: tripTitle,
                        days: nonEmptyDays
                    )
                    .aspectRatio(3.0 / 4.0, contentMode: .fit)
                    .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                    .shadow(color: Color.black.opacity(0.14), radius: 14, y: 6)
                    .padding(.horizontal, 18)

                    if let toast = saveToast {
                        Text(toast)
                            .font(.system(size: 13, weight: .bold, design: .rounded))
                            .foregroundStyle(Color(hex: "#1E8A63"))
                            .padding(.horizontal, 14)
                            .padding(.vertical, 6)
                            .background(Capsule().fill(Color(hex: "#2BB888").opacity(0.16)))
                    }

                    Spacer(minLength: 4)

                    HStack(spacing: 10) {
                        Button {
                            Task {
                                let img = await renderCardImage()
                                renderedImage = img
                                if let img {
                                    let ok = await PhotoLibrarySaver.save(img)
                                    saveToast = ok ? L10n.planExportSaved : L10n.planExportFailed
                                }
                            }
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: "square.and.arrow.down.fill")
                                    .font(.system(size: 13.5, weight: .bold))
                                Text(L10n.planExportSave)
                                    .font(.system(size: 14, weight: .heavy, design: .rounded))
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.82)
                            }
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .frame(height: 46)
                            .background(
                                RoundedRectangle(cornerRadius: 15, style: .continuous)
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

                        Button {
                            Task {
                                if renderedImage == nil {
                                    renderedImage = await renderCardImage()
                                }
                                if renderedImage != nil {
                                    showShareSheet = true
                                }
                            }
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: "paperplane.fill")
                                    .font(.system(size: 13.5, weight: .bold))
                                Text(L10n.planExportShare)
                                    .font(.system(size: 14, weight: .heavy, design: .rounded))
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.82)
                            }
                            .foregroundStyle(theme.palette.textTitle)
                            .frame(maxWidth: .infinity)
                            .frame(height: 46)
                            .background(
                                RoundedRectangle(cornerRadius: 15, style: .continuous)
                                    .fill(theme.palette.cardBg)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 15, style: .continuous)
                                            .stroke(theme.palette.cardBorder, lineWidth: 1.2)
                                    )
                            )
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, 18)
                    .padding(.bottom, 16)
                }
            }
            .navigationTitle(L10n.planExportTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(L10n.spotsDone) { dismiss() }
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                }
            }
            .sheet(isPresented: $showShareSheet) {
                if let img = renderedImage {
                    ItineraryActivitySheet(image: img)
                }
            }
        }
    }

    @MainActor
    private func renderCardImage() async -> UIImage? {
        let canvas = ItineraryCardCanvas(tripTitle: tripTitle, days: nonEmptyDays)
            .frame(width: 390, height: 520)
        let renderer = ImageRenderer(content: canvas)
        renderer.scale = 3.0
        return renderer.uiImage
    }
}

/// Crisp 3:4 pastel journal itinerary card (390 x 520 logical, rendered at 3x = 1170 x 1560).
private struct ItineraryCardCanvas: View {
    var tripTitle: String
    var days: [ItineraryDay]

    private var visibleDays: [ItineraryDay] {
        Array(days.prefix(3))
    }

    private var maxStopsPerDay: Int {
        switch visibleDays.count {
        case 1: return 6
        case 2: return 4
        default: return 3
        }
    }

    var body: some View {
        ZStack {
            // Soft pastel cream grid paper background
            Color(hex: "#FFF9F4")
            Canvas { ctx, size in
                let step: CGFloat = 18
                var path = Path()
                var x: CGFloat = 0
                while x <= size.width {
                    path.move(to: CGPoint(x: x, y: 0))
                    path.addLine(to: CGPoint(x: x, y: size.height))
                    x += step
                }
                var y: CGFloat = 0
                while y <= size.height {
                    path.move(to: CGPoint(x: 0, y: y))
                    path.addLine(to: CGPoint(x: size.width, y: y))
                    y += step
                }
                ctx.stroke(path, with: .color(Color(hex: "#F2DCE4").opacity(0.55)), lineWidth: 0.6)
            }

            VStack(alignment: .leading, spacing: 11) {
                // Header with travel cat & trip title
                HStack(spacing: 10) {
                    Image("sticker_cat_travel")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 44, height: 44)

                    VStack(alignment: .leading, spacing: 2) {
                        Text("JAPAN TRIP JOURNAL")
                            .font(.system(size: 9.5, weight: .heavy, design: .rounded))
                            .tracking(1.4)
                            .foregroundStyle(Color(hex: "#E66D9B"))
                        Text(tripTitle)
                            .font(.system(size: 18, weight: .heavy, design: .rounded))
                            .foregroundStyle(Color(hex: "#46313B"))
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                    }
                    Spacer(minLength: 0)
                }
                .padding(.top, 4)

                // Day timeline cards
                VStack(spacing: 9) {
                    ForEach(visibleDays) { day in
                        dayTimelineBox(day)
                    }
                }

                Spacer(minLength: 2)

                // Clean footer watermark
                HStack {
                    Text("🐾")
                        .font(.system(size: 11))
                    Text(L10n.planExportWatermark)
                        .font(.system(size: 10.5, weight: .bold, design: .rounded))
                        .foregroundStyle(Color(hex: "#9E7E8B"))
                    Spacer()
                    Text("\(days.count)D · \(days.reduce(0) { $0 + $1.stops.count }) SPOTS")
                        .font(.system(size: 9.5, weight: .heavy, design: .rounded))
                        .foregroundStyle(Color(hex: "#C58AA1"))
                }
                .padding(.top, 2)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 18)
        }
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(Color(hex: "#F4B9CE"), lineWidth: 2)
                .padding(8)
        )
    }

    private func dayTimelineBox(_ day: ItineraryDay) -> some View {
        let accent = dayBadgeColor(day.dayIndex)
        let shownStops = Array(day.stops.prefix(maxStopsPerDay))
        let overflow = max(0, day.stops.count - shownStops.count)

        return VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Text(L10n.planDayLabel(day.dayIndex))
                    .font(.system(size: 11.5, weight: .heavy, design: .rounded))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(accent))
                Spacer()
            }

            VStack(alignment: .leading, spacing: 5) {
                ForEach(Array(shownStops.enumerated()), id: \.element.id) { idx, stop in
                    HStack(alignment: .center, spacing: 7) {
                        Text("\(idx + 1)")
                            .font(.system(size: 9.5, weight: .heavy, design: .rounded))
                            .foregroundStyle(accent)
                            .frame(width: 17, height: 17)
                            .background(Circle().fill(accent.opacity(0.16)))

                        Text(stop.title)
                            .font(.system(size: 12.5, weight: .bold, design: .rounded))
                            .foregroundStyle(Color(hex: "#46313B"))
                            .lineLimit(1)

                        Spacer(minLength: 4)

                        if let prefCode = stop.prefectureCode,
                           let pref = PrefectureCatalog.prefecture(code: prefCode) {
                            Text(pref.shortName)
                                .font(.system(size: 9.5, weight: .bold, design: .rounded))
                                .foregroundStyle(Color(hex: "#8A6D78"))
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Capsule().fill(Color(hex: "#F6EBF0")))
                        }
                    }
                }
                if overflow > 0 {
                    Text("+ \(overflow) ...")
                        .font(.system(size: 10.5, weight: .bold, design: .rounded))
                        .foregroundStyle(Color(hex: "#9E7E8B"))
                        .padding(.leading, 24)
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color.white.opacity(0.92))
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(accent.opacity(0.28), lineWidth: 1)
                )
        )
    }

    private func dayBadgeColor(_ dayIndex: Int) -> Color {
        switch dayIndex {
        case 1: return Color(hex: "#EC6B99")
        case 2: return Color(hex: "#45A5D5")
        case 3: return Color(hex: "#39A984")
        case 4: return Color(hex: "#E58B3B")
        default: return Color(hex: "#8E6CE0")
        }
    }
}

private struct ItineraryActivitySheet: UIViewControllerRepresentable {
    var image: UIImage

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: [image], applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}
