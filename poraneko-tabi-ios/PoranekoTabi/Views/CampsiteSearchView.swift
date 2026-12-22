import CoreLocation
import SwiftUI
import UIKit

// MARK: - T-72 campsite search (list, by prefecture, nearby, detail, booking link)

private enum CampStyle {
    static let green = Color(hex: "#4E9F6D")
    static let greenTop = Color(hex: "#7CC496")
    static let paper = Color(hex: "#FFFDF6")
}

enum CampDistance {
    static func text(_ meters: CLLocationDistance) -> String {
        if meters < 1000 { return L10n.campsDistanceM(Int(meters.rounded())) }
        let km = meters / 1000
        return L10n.campsDistanceKm(km < 10 ? String(format: "%.1f", km) : String(format: "%.0f", km))
    }
}

/// Same hand-drawn tent placeholder for every campsite without a licensed photo.
struct CampsitePlaceholder: View {
    var compact = false

    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(hex: "#E4F1E4"), Color(hex: "#CFE5D3")], startPoint: .top, endPoint: .bottom)
            GeometryReader { geo in
                let w = geo.size.width
                let h = geo.size.height
                Path { p in
                    p.move(to: CGPoint(x: 0, y: h * 0.72))
                    p.addQuadCurve(to: CGPoint(x: w, y: h * 0.70), control: CGPoint(x: w * 0.5, y: h * 0.58))
                    p.addLine(to: CGPoint(x: w, y: h))
                    p.addLine(to: CGPoint(x: 0, y: h))
                    p.closeSubpath()
                }
                .fill(Color(hex: "#A9CF9C"))
                // tent
                Path { p in
                    p.move(to: CGPoint(x: w * 0.50, y: h * 0.30))
                    p.addLine(to: CGPoint(x: w * 0.22, y: h * 0.78))
                    p.addLine(to: CGPoint(x: w * 0.78, y: h * 0.78))
                    p.closeSubpath()
                }
                .fill(Color(hex: "#F6B26B"))
                Path { p in
                    p.move(to: CGPoint(x: w * 0.50, y: h * 0.30))
                    p.addLine(to: CGPoint(x: w * 0.40, y: h * 0.78))
                    p.addLine(to: CGPoint(x: w * 0.60, y: h * 0.78))
                    p.closeSubpath()
                }
                .fill(Color(hex: "#FFF3DC"))
                Path { p in
                    p.move(to: CGPoint(x: w * 0.50, y: h * 0.30))
                    p.addLine(to: CGPoint(x: w * 0.22, y: h * 0.78))
                    p.addLine(to: CGPoint(x: w * 0.78, y: h * 0.78))
                    p.closeSubpath()
                }
                .stroke(Color(hex: "#8A5A33"), lineWidth: compact ? 1.2 : 2)
                // little pine
                Path { p in
                    p.move(to: CGPoint(x: w * 0.84, y: h * 0.46))
                    p.addLine(to: CGPoint(x: w * 0.76, y: h * 0.74))
                    p.addLine(to: CGPoint(x: w * 0.92, y: h * 0.74))
                    p.closeSubpath()
                }
                .fill(Color(hex: "#5C9E6B"))
            }
        }
        .accessibilityLabel(L10n.campsNoPhoto)
    }
}

struct CampsiteThumb: View {
    let camp: Campsite
    var cornerRadius: CGFloat = 12

    var body: some View {
        Group {
            if let image = CampsitePhotoLoader.photo(for: camp) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                CampsitePlaceholder(compact: true)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
    }
}

struct CampsiteSearchView: View {
    private enum Mode: String { case prefecture, nearby }

    @EnvironmentObject private var theme: ThemeManager
    @EnvironmentObject private var language: AppLanguage
    @Environment(\.dismiss) private var dismiss
    @StateObject private var locator = CampsiteLocator()
    @State private var mode: Mode = .prefecture
    @State private var selectedPref: String?
    @State private var query = ""
    @State private var mapSelection: Campsite?

    private var ink: Color { theme.palette.textTitle }
    private var inkSoft: Color { theme.palette.textSecondary }
    private var card: Color { theme.palette.cardBg }
    private var border: Color { theme.palette.cardBorder }

    var body: some View {
        NavigationStack {
            ZStack {
                LinearGradient(colors: [theme.palette.bgTop, theme.palette.bgBottom], startPoint: .top, endPoint: .bottom)
                    .ignoresSafeArea()
                VStack(spacing: 10) {
                    modePicker
                        .padding(.horizontal, 16)
                    content
                }
                .padding(.top, 6)
            }
            .navigationTitle(L10n.campsTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(L10n.spotsDone) { dismiss() }
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                        .accessibilityIdentifier("camps.close")
                }
            }
            .navigationDestination(for: Campsite.self) { camp in
                CampsiteDetailView(camp: camp)
            }
            .navigationDestination(isPresented: Binding(
                get: { mapSelection != nil },
                set: { if !$0 { mapSelection = nil } }
            )) {
                if let camp = mapSelection {
                    CampsiteDetailView(camp: camp)
                }
            }
        }
        .accessibilityIdentifier("screen.camps")
    }

    private var modePicker: some View {
        HStack(spacing: 6) {
            modeButton(.prefecture, title: L10n.campsTabPref, icon: "map.fill", id: "camps.mode.pref")
            modeButton(.nearby, title: L10n.campsTabNearby, icon: "location.fill", id: "camps.mode.nearby")
        }
        .padding(4)
        .background(Capsule().fill(card.opacity(0.9)))
        .overlay(Capsule().stroke(border, lineWidth: 1.2))
    }

    private func modeButton(_ m: Mode, title: String, icon: String, id: String) -> some View {
        Button {
            withAnimation(.easeInOut(duration: 0.2)) { mode = m }
            query = ""
            if m == .nearby, locator.state == .idle { locator.start() }
        } label: {
            HStack(spacing: 5) {
                Image(systemName: icon).font(.system(size: 12, weight: .bold))
                Text(title).font(.system(size: 14, weight: .heavy, design: .rounded))
            }
            .foregroundStyle(mode == m ? Color.white : ink)
            .frame(maxWidth: .infinity, minHeight: 36)
            .background(Capsule().fill(mode == m ? CampStyle.green : Color.clear))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(id)
    }

    @ViewBuilder
    private var content: some View {
        switch mode {
        case .prefecture:
            if let code = selectedPref {
                prefectureList(code)
            } else {
                prefecturePicker
            }
        case .nearby:
            nearbyMap
        }
    }

    // MARK: Prefecture picker

    private var prefecturePicker: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text(L10n.campsPickPref)
                    .font(.system(size: 15, weight: .heavy, design: .rounded))
                    .foregroundStyle(ink)
                    .padding(.horizontal, 4)
                ForEach(JapanRegion.allCases) { region in
                    let prefs = PrefectureCatalog.inRegion(region).filter { CampsiteCatalog.count(inPrefecture: $0.code) > 0 }
                    if !prefs.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            Text(L10n.region(region))
                                .font(.system(size: 12.5, weight: .heavy, design: .rounded))
                                .foregroundStyle(CampStyle.green)
                            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 3), spacing: 8) {
                                ForEach(prefs) { pref in
                                    let n = CampsiteCatalog.count(inPrefecture: pref.code)
                                    Button {
                                        selectedPref = pref.code
                                        query = ""
                                    } label: {
                                        VStack(spacing: 2) {
                                            Text(pref.localizedName)
                                                .font(.system(size: 13.5, weight: .heavy, design: .rounded))
                                                .foregroundStyle(ink)
                                                .lineLimit(1)
                                                .minimumScaleFactor(0.7)
                                            Text("\(n)")
                                                .font(.system(size: 11, weight: .bold, design: .rounded))
                                                .foregroundStyle(inkSoft)
                                        }
                                        .frame(maxWidth: .infinity, minHeight: 50)
                                        .background(RoundedRectangle(cornerRadius: 13, style: .continuous).fill(card.opacity(0.95)))
                                        .overlay(RoundedRectangle(cornerRadius: 13, style: .continuous).stroke(border, lineWidth: 1.1))
                                    }
                                    .buttonStyle(.plain)
                                    .accessibilityIdentifier("camps.pref.\(pref.code)")
                                }
                            }
                        }
                    }
                }
                sourceNote
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 30)
        }
        .accessibilityIdentifier("camps.prefectures")
    }

    // MARK: Lists

    private func prefectureList(_ code: String) -> some View {
        let pref = PrefectureCatalog.prefecture(code: code)
        let list = CampsiteCatalog.search(query, in: CampsiteCatalog.camps(inPrefecture: code))
        return VStack(spacing: 8) {
            HStack {
                Button {
                    selectedPref = nil
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "chevron.left").font(.system(size: 11, weight: .heavy))
                        Text(L10n.campsChangePref)
                    }
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .foregroundStyle(CampStyle.green)
                }
                .accessibilityIdentifier("camps.changePref")
                Spacer()
                Text(pref?.localizedName ?? code)
                    .font(.system(size: 15, weight: .heavy, design: .rounded))
                    .foregroundStyle(ink)
                Spacer()
                Text(L10n.campsCount(list.count))
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .foregroundStyle(inkSoft)
            }
            .padding(.horizontal, 18)
            searchField
            campList(list.map { ($0, nil) }, id: "camps.list.pref")
        }
    }

    /// Nearby tab: big zoomable illustrated map with every campsite marked (clusters when zoomed out).
    private var nearbyMap: some View {
        CampsiteMapView(
            userLocation: locator.state == .located ? locator.location : nil,
            locationState: locator.state,
            onLocate: { locator.start() }
        ) { camp in
            mapSelection = camp
        }
        .padding(.horizontal, 10)
        .padding(.bottom, 10)
        .onAppear { if locator.state == .idle { locator.start() } }
        .accessibilityIdentifier("camps.map.container")
    }

    @ViewBuilder
    private var nearbyList: some View {
        switch locator.state {
        case .located:
            if let loc = locator.location {
                let near = CampsiteCatalog.nearest(to: loc, limit: 80)
                let filtered = near.filter { pair in
                    let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
                    return q.isEmpty || pair.camp.name.localizedCaseInsensitiveContains(q) || (pair.camp.nameEN?.localizedCaseInsensitiveContains(q) ?? false)
                }
                VStack(spacing: 8) {
                    searchField
                    campList(filtered.map { ($0.camp, Optional($0.meters)) }, id: "camps.list.nearby")
                }
            } else {
                statusCard(text: L10n.campsFailed, retry: true)
            }
        case .denied:
            statusCard(text: L10n.campsDenied, retry: false, settings: true)
        case .failed:
            statusCard(text: L10n.campsFailed, retry: true)
        default:
            VStack(spacing: 10) {
                ProgressView()
                Text(L10n.campsLocating)
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                    .foregroundStyle(inkSoft)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .onAppear { if locator.state == .idle { locator.start() } }
        }
    }

    private func statusCard(text: String, retry: Bool, settings: Bool = false) -> some View {
        VStack(spacing: 14) {
            Image(systemName: "location.slash")
                .font(.system(size: 30, weight: .bold))
                .foregroundStyle(CampStyle.green)
            Text(text)
                .font(.system(size: 13.5, weight: .semibold, design: .rounded))
                .foregroundStyle(ink)
                .multilineTextAlignment(.center)
            HStack(spacing: 10) {
                if retry {
                    Button(L10n.campsRetry) { locator.start() }
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                }
                if settings, let url = URL(string: UIApplication.openSettingsURLString) {
                    Link(L10n.campsOpenSettings, destination: url)
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                }
                Button(L10n.campsTabPref) { mode = .prefecture }
                    .font(.system(size: 13, weight: .bold, design: .rounded))
            }
            .tint(CampStyle.green)
        }
        .padding(20)
        .frame(maxWidth: .infinity)
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(card.opacity(0.95)))
        .padding(16)
        .frame(maxHeight: .infinity, alignment: .top)
    }

    private var searchField: some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(inkSoft)
            TextField(L10n.campsSearchPlaceholder, text: $query)
                .font(.system(size: 13.5, weight: .semibold, design: .rounded))
                .autocorrectionDisabled()
            if !query.isEmpty {
                Button { query = "" } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(inkSoft)
                }
            }
        }
        .padding(.horizontal, 12)
        .frame(height: 38)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(card.opacity(0.95)))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(border, lineWidth: 1.1))
        .padding(.horizontal, 16)
    }

    private func campList(_ items: [(Campsite, CLLocationDistance?)], id: String) -> some View {
        ScrollView {
            LazyVStack(spacing: 10) {
                if items.isEmpty {
                    Text(L10n.campsNone)
                        .font(.system(size: 13.5, weight: .semibold, design: .rounded))
                        .foregroundStyle(inkSoft)
                        .padding(.top, 30)
                }
                ForEach(items, id: \.0.id) { item in
                    NavigationLink(value: item.0) {
                        campRow(item.0, meters: item.1)
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("camps.row.\(item.0.id)")
                }
                sourceNote
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 30)
        }
        .accessibilityIdentifier(id)
    }

    private func campRow(_ camp: Campsite, meters: CLLocationDistance?) -> some View {
        HStack(spacing: 11) {
            CampsiteThumb(camp: camp)
                .frame(width: 84, height: 64)
                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(border, lineWidth: 1))
            VStack(alignment: .leading, spacing: 4) {
                Text(camp.displayName)
                    .font(.system(size: 14.5, weight: .heavy, design: .rounded))
                    .foregroundStyle(ink)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                HStack(spacing: 6) {
                    Text(camp.locationLine)
                    if let meters { Text("· " + CampDistance.text(meters)) }
                    if camp.rv == 1 { Text("· " + L10n.campsRV) }
                }
                .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                .foregroundStyle(inkSoft)
                .lineLimit(1)
            }
            Spacer(minLength: 4)
            Image(systemName: "chevron.right")
                .font(.system(size: 11, weight: .heavy))
                .foregroundStyle(inkSoft.opacity(0.7))
        }
        .padding(9)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(card.opacity(0.96)))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(border, lineWidth: 1.1))
    }

    private var sourceNote: some View {
        Text(L10n.campsDataSource)
            .font(.system(size: 10.5, weight: .medium, design: .rounded))
            .foregroundStyle(inkSoft)
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, 8)
    }
}

// MARK: - Detail

struct CampsiteDetailView: View {
    let camp: Campsite

    @EnvironmentObject private var theme: ThemeManager
    @Environment(\.openURL) private var openURL

    private var ink: Color { theme.palette.textTitle }
    private var inkSoft: Color { theme.palette.textSecondary }
    private var card: Color { theme.palette.cardBg }
    private var border: Color { theme.palette.cardBorder }

    var body: some View {
        ZStack {
            LinearGradient(colors: [theme.palette.bgTop, theme.palette.bgBottom], startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    photoCard
                    infoCard
                    if camp.hasBookingPage {
                        bookingCard
                    }
                    Text(L10n.campsDataSource)
                        .font(.system(size: 10.5, weight: .medium, design: .rounded))
                        .foregroundStyle(inkSoft)
                        .padding(.horizontal, 4)
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 30)
            }
        }
        .navigationTitle(L10n.campsDetailTitle)
        .navigationBarTitleDisplayMode(.inline)
        .accessibilityIdentifier("screen.campDetail")
    }

    private var photoCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            Group {
                if let image = CampsitePhotoLoader.photo(for: camp) {
                    Color.clear
                        .aspectRatio(4.0 / 3.0, contentMode: .fit)
                        .overlay(
                            Image(uiImage: image)
                                .resizable()
                                .scaledToFill()
                        )
                        .clipped()
                } else {
                    CampsitePlaceholder()
                        .aspectRatio(4.0 / 3.0, contentMode: .fit)
                        .overlay(alignment: .bottom) {
                            Text(L10n.campsNoPhoto)
                                .font(.system(size: 11.5, weight: .bold, design: .rounded))
                                .foregroundStyle(Color(hex: "#4D6B52"))
                                .padding(.horizontal, 10)
                                .padding(.vertical, 4)
                                .background(Capsule().fill(Color.white.opacity(0.8)))
                                .padding(.bottom, 10)
                        }
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
            .padding(10)
            .padding(.bottom, 6)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(Color.white)
                    .shadow(color: Color.black.opacity(0.12), radius: 6, y: 3)
            )
            .overlay(alignment: .top) {
                WashiTape(color: Color(hex: "#B7DCBE")).frame(width: 78, height: 20).rotationEffect(.degrees(-3))
                    .offset(y: -8)
            }
            .accessibilityIdentifier(camp.photo == nil ? "camp.photo.placeholder" : "camp.photo.real")

            if let credit = CampsitePhotoLoader.credits[camp.id], camp.photo != nil {
                Group {
                    if let link = URL(string: credit.page) {
                        Link(L10n.campsPhotoCredit(credit.author, credit.license), destination: link)
                    } else {
                        Text(L10n.campsPhotoCredit(credit.author, credit.license))
                    }
                }
                .font(.system(size: 10.5, weight: .medium, design: .rounded))
                .foregroundStyle(inkSoft)
                .padding(.horizontal, 4)
            }
        }
        .padding(.top, 8)
    }

    private var infoCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(camp.displayName)
                .font(.system(size: 20, weight: .heavy, design: .rounded))
                .foregroundStyle(ink)
                .fixedSize(horizontal: false, vertical: true)
            if AppLanguage.isEnglish, let en = camp.nameEN, !en.isEmpty, en != camp.name {
                Text(camp.name)
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                    .foregroundStyle(inkSoft)
            } else if !AppLanguage.isEnglish, let en = camp.nameEN, !en.isEmpty {
                Text(en)
                    .font(.system(size: 12.5, weight: .semibold, design: .rounded))
                    .foregroundStyle(inkSoft)
            }
            HStack(spacing: 6) {
                Label(camp.locationLine, systemImage: "mappin.and.ellipse")
                if camp.rv == 1 { Text("· " + L10n.campsRV) }
            }
            .font(.system(size: 13, weight: .bold, design: .rounded))
            .foregroundStyle(CampStyle.green)

            if let phone = camp.phone, !phone.isEmpty {
                if let tel = URL(string: "tel://" + phone.filter { $0.isNumber || $0 == "+" }) {
                    Link(destination: tel) {
                        infoLine(icon: "phone.fill", title: L10n.campsPhone, value: phone)
                    }
                }
            }
            if let site = camp.websiteURL {
                Link(destination: site) {
                    infoLine(icon: "globe", title: L10n.campsWebsite, value: site.host ?? site.absoluteString)
                }
            }
            if let maps = camp.appleMapsURL {
                Link(destination: maps) {
                    infoLine(icon: "map.fill", title: L10n.campsMap, value: String(format: "%.4f, %.4f", camp.lat, camp.lon))
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(card.opacity(0.96)))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(border, lineWidth: 1.2))
    }

    private func infoLine(icon: String, title: String, value: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: icon)
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(CampStyle.green)
                .frame(width: 18)
            Text(title)
                .font(.system(size: 12.5, weight: .bold, design: .rounded))
                .foregroundStyle(inkSoft)
            Text(value)
                .font(.system(size: 12.5, weight: .semibold, design: .rounded))
                .foregroundStyle(ink)
                .lineLimit(1)
            Spacer(minLength: 0)
            Image(systemName: "arrow.up.right")
                .font(.system(size: 10, weight: .heavy))
                .foregroundStyle(inkSoft.opacity(0.7))
        }
    }

    private var bookingCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Button {
                if let url = camp.bookingPageURL { openURL(url) }
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "tent.fill")
                        .font(.system(size: 15, weight: .bold))
                    Text(L10n.campsBook)
                        .font(.system(size: 16, weight: .heavy, design: .rounded))
                    Image(systemName: "arrow.up.right.square")
                        .font(.system(size: 13, weight: .bold))
                }
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity, minHeight: 50)
                .background(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(LinearGradient(colors: [CampStyle.greenTop, CampStyle.green], startPoint: .top, endPoint: .bottom))
                        .shadow(color: CampStyle.green.opacity(0.3), radius: 6, y: 3)
                )
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("camp.book")

            Text(camp.bookingGoesToOwnSite ? L10n.campsBookOwnSite : L10n.campsBookSearch)
                .font(.system(size: 11, weight: .medium, design: .rounded))
                .foregroundStyle(inkSoft)
                .padding(.horizontal, 4)
        }
    }
}
