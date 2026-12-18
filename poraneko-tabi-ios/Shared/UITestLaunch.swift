import Foundation

enum UITestLaunch {
    /// Passed by the screenshot UI test so the first launch already has sample memories.
    static let demoDataArgument = "-UITEST_DEMO_DATA"

    static var requestsDemoData: Bool {
        ProcessInfo.processInfo.arguments.contains(demoDataArgument)
    }
}
