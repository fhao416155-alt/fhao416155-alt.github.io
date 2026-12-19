import SwiftUI

struct RootView: View {
    @EnvironmentObject private var store: LocalStore
    @EnvironmentObject private var theme: ThemeManager
    @EnvironmentObject private var language: AppLanguage
    @State private var tab: AppTab = .journal
    @State private var showCapture = false

    var body: some View {
        ZStack {
            AppCanvas()
            Group {
                switch tab {
                case .journal:
                    HomeView(showCapture: $showCapture) { tab = $0 }
                case .map:
                    JapanMapScreen { tab = .cat }
                case .tickets:
                    TicketFolderView(isRootTab: true)
                case .cat:
                    CatCompanionView()
                }
            }
            .padding(.bottom, 92)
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
        .preferredColorScheme(theme.palette.prefersDarkChrome ? .dark : .light)
        // Re-reading the language here makes the whole screen tree refresh when the in-app language changes.
        .environment(\.locale, language.locale)
    }
}
