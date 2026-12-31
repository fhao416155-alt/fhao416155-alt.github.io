import SwiftUI
import UIKit

@main
struct PoranekoTabiApp: App {
    @StateObject private var store = LocalStore()
    @StateObject private var theme = ThemeManager()
    @StateObject private var language = AppLanguage.shared
    @ObservedObject private var subscription = SubscriptionManager.shared
    @StateObject private var collectionLocator = CollectionLocationUnlocker()
    @Environment(\.scenePhase) private var scenePhase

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
                .environmentObject(subscription)
                .environmentObject(collectionLocator)
                // System controls such as the date picker follow the in-app language too.
                .environment(\.locale, language.locale)
                .onAppear {
                    subscription.start()
                    if scenePhase == .active { collectionLocator.activate(store: store) }
                }
                .onChange(of: scenePhase) { phase in
                    switch phase {
                    case .active:
                        collectionLocator.activate(store: store)
                    case .background:
                        collectionLocator.stop()
                    case .inactive:
                        break
                    @unknown default:
                        break
                    }
                }
        }
    }
}
