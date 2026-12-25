import Foundation

enum UITestLaunch {
    static let demoDataArgument = "-UITEST_DEMO_DATA"
    /// Forces subscription locked / paywall for screenshot tests. Other UITests should NOT pass this.
    static let forceLockedArgument = "-UITEST_FORCE_LOCKED"

    static var requestsDemoData: Bool {
        ProcessInfo.processInfo.arguments.contains(demoDataArgument)
    }

    static var forceLocked: Bool {
        ProcessInfo.processInfo.arguments.contains(forceLockedArgument)
    }
}
