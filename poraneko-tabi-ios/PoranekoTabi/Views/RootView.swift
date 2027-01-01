import SwiftUI

private struct DeepLinkedEntryBox: Identifiable {
    let id: UUID
}

struct RootView: View {
    @EnvironmentObject private var store: LocalStore
    @EnvironmentObject private var theme: ThemeManager
    @EnvironmentObject private var language: AppLanguage
    @EnvironmentObject private var subscription: SubscriptionManager
    @EnvironmentObject private var collectionLocator: CollectionLocationUnlocker
    @State private var tab: AppTab = .journal
    @State private var showCapture = false
    @State private var activeHomeSheet: HomeSheet?
    @State private var deepLinkedEntryBox: DeepLinkedEntryBox?

    var body: some View {
        ZStack {
            if tab == .settings, let style = SettingsSkinStyle.current(theme) {
                // One continuous background extends underneath the bottom navigation area.
                SettingsSkinBackground(style: style)
            } else if tab != .journal {
                AppCanvas()
                    .allowsHitTesting(false)
            }
            Group {
                switch tab {
                case .journal:
                    HomeView(
                        showCapture: $showCapture,
                        onOpenSheet: { activeHomeSheet = $0 },
                        switchTab: { tab = $0 }
                    )
                case .map:
                    JapanMapScreen { tab = .cat }
                        .padding(.bottom, 92)
                case .tickets:
                    TicketFolderView(isRootTab: true)
                        .padding(.bottom, 92)
                case .cat:
                    CatCompanionView()
                        .padding(.bottom, 92)
                case .settings:
                    SettingsView()
                        .environment(\.rootProvidesSettingsBackground, SettingsSkinStyle.current(theme) != nil)
                        .padding(.bottom, 84)
                }
            }
            // Bottom bar docked to the very bottom edge of the screen.
            GeometryReader { proxy in
                let bottomInset = max(0, proxy.safeAreaInsets.bottom)
                VStack(spacing: 0) {
                    Spacer(minLength: 0)
                    FloatingTabBar(tab: $tab, bottomInset: bottomInset) {
                        if subscription.requireCreateAccess() {
                            showCapture = true
                        }
                    }
                }
                .frame(width: proxy.size.width, height: proxy.size.height + bottomInset, alignment: .bottom)
                .frame(width: proxy.size.width, height: proxy.size.height, alignment: .top)
            }
        }
        .fullScreenCover(isPresented: $showCapture) {
            CaptureFlowView()
                .environmentObject(store)
                .environmentObject(theme)
                .environmentObject(language)
        }
        .sheet(item: $activeHomeSheet) { sheet in
            Group {
                switch sheet {
                case .theme:
                    ThemePickerSheet()
                case .notices:
                    NoticesSheet()
                case .export:
                    TravelCollageStudioView()
                case .stampBook:
                    SpotStampBookView()
                case .reportCard:
                    TravelReportCardView()
                case .camps:
                    CampsiteSearchView()
                }
            }
            .environmentObject(store)
            .environmentObject(theme)
            .environmentObject(language)
            .environmentObject(subscription)
        }
        .sheet(item: $deepLinkedEntryBox) { box in
            NavigationStack {
                EntryDetailView(entryID: box.id)
                    .toolbar {
                        ToolbarItem(placement: .topBarTrailing) {
                            Button(L10n.reportDone) { deepLinkedEntryBox = nil }
                                .font(.system(size: 14, weight: .bold, design: .rounded))
                        }
                    }
            }
            .environmentObject(store)
            .environmentObject(theme)
            .environmentObject(language)
        }
        .sheet(isPresented: $subscription.showPaywall) {
            PaywallView()
                .environmentObject(subscription)
                .environmentObject(theme)
                .environmentObject(language)
        }
        .onChange(of: tab) { newTab in
            if newTab == .cat || newTab == .map {
                collectionLocator.activate(store: store)
                collectionLocator.requestPermissionForCollection()
            }
        }
        .onOpenURL { url in
            handleDeepLink(url)
        }
        .preferredColorScheme(theme.palette.prefersDarkChrome && !(tab == .settings && SettingsSkinStyle.current(theme) != nil) ? .dark : .light)
        // Re-reading the language here makes the whole screen tree refresh when the in-app language changes.
        .environment(\.locale, language.locale)
        .modifier(TopSafeAreaInsetReader())
    }

    private func handleDeepLink(_ url: URL) {
        guard url.scheme?.lowercased() == "poranekotabi" else { return }
        let host = url.host?.lowercased() ?? ""
        if host == "entry" {
            let rawID = url.pathComponents.last(where: { $0 != "/" }) ?? url.lastPathComponent
            guard let uuid = UUID(uuidString: rawID), store.entry(id: uuid) != nil else {
                tab = .journal
                return
            }
            tab = .journal
            activeHomeSheet = nil
            showCapture = false
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                deepLinkedEntryBox = DeepLinkedEntryBox(id: uuid)
            }
        } else if host == "report" {
            tab = .journal
            activeHomeSheet = .reportCard
        } else {
            tab = .journal
        }
    }
}
