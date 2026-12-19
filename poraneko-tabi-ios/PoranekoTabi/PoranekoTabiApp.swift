import SwiftUI
import UIKit

@main
struct PoranekoTabiApp: App {
    @StateObject private var store = LocalStore()
    @StateObject private var theme = ThemeManager()
    @StateObject private var language = AppLanguage.shared

    init() {
        if UITestLaunch.requestsDemoData {
            UIView.setAnimationsEnabled(false)
        }
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
                .environmentObject(theme)
                .environmentObject(language)
                // System controls such as the date picker follow the in-app language too.
                .environment(\.locale, language.locale)
        }
    }
}
