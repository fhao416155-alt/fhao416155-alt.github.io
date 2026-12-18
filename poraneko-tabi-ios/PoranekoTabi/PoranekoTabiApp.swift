import SwiftUI
import UIKit

@main
struct PoranekoTabiApp: App {
    @StateObject private var store = LocalStore()
    @StateObject private var theme = ThemeManager()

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
        }
    }
}
