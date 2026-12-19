import SwiftUI

struct RootView: View {
    @EnvironmentObject private var store: LocalStore
    @EnvironmentObject private var theme: ThemeManager
    @EnvironmentObject private var language: AppLanguage
    @State private var tab: AppTab = .journal
    @State private var showCapture = false
    @State private var activeHomeSheet: HomeSheet?

    var body: some View {
        ZStack {
            if tab != .journal {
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
                }
            }
            VStack {
                Spacer()
                FloatingTabBar(tab: $tab) {
                    showCapture = true
                }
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
                    NoticesSheet(openTheme: {
                        activeHomeSheet = nil
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                            activeHomeSheet = .theme
                        }
                    })
                case .export:
                    TravelCollageStudioView()
                case .stampBook:
                    SpotStampBookView()
                }
            }
            .environmentObject(store)
            .environmentObject(theme)
            .environmentObject(language)
        }
        .preferredColorScheme(theme.palette.prefersDarkChrome ? .dark : .light)
        // Re-reading the language here makes the whole screen tree refresh when the in-app language changes.
        .environment(\.locale, language.locale)
    }
}
