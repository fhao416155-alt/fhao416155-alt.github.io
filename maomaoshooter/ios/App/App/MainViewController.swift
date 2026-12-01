import UIKit
import AVFoundation
import Capacitor

/// 小猫大乱斗 root view controller: stock Capacitor bridge, landscape only, full screen.
class MainViewController: CAPBridgeViewController {
    override func viewDidLoad() {
        super.viewDidLoad()
        // Game sound: mixes with the user's music and follows the silent switch (standard for games).
        try? AVAudioSession.sharedInstance().setCategory(.ambient, mode: .default, options: [])
        try? AVAudioSession.sharedInstance().setActive(true)
        // The canvas is the whole screen: no bounce, no zoom, no swipe-back, no inset adjustment.
        webView?.scrollView.bounces = false
        webView?.scrollView.alwaysBounceVertical = false
        webView?.scrollView.alwaysBounceHorizontal = false
        webView?.scrollView.isScrollEnabled = false
        webView?.scrollView.contentInsetAdjustmentBehavior = .never
        webView?.allowsBackForwardNavigationGestures = false
        let bg = UIColor(red: 0x1E / 255.0, green: 0x14 / 255.0, blue: 0x0C / 255.0, alpha: 1)
        view.backgroundColor = bg
        webView?.backgroundColor = bg
        webView?.isOpaque = false
    }

    // Landscape only (either side; the notch side is handled by CSS safe-area insets in the game).
    override var supportedInterfaceOrientations: UIInterfaceOrientationMask { .landscape }
    override var preferredInterfaceOrientationForPresentation: UIInterfaceOrientation { .landscapeRight }
    override var shouldAutorotate: Bool { true }
    // Full-screen game: no status bar (Info.plist UIStatusBarHidden + Capacitor SystemBars).
    // Do not override prefersHomeIndicatorAutoHidden: Capacitor 8's SystemBars plugin already
    // overrides it as public (not open) on CAPBridgeViewController, so a subclass in this
    // module cannot override it (Swift: "overriding non-open property outside of its defining
    // module"). Hide the home indicator via plugins.SystemBars.hidden in capacitor.config.json.
    // Edge swipes need a second swipe so thumbs on the joysticks don't trigger Control Center / Home.
    override var prefersStatusBarHidden: Bool { true }
    override var preferredScreenEdgesDeferringSystemGestures: UIRectEdge { .all }
}
