import UIKit
import Capacitor

/// Root view controller: the stock Capacitor bridge + our in-app plugins.
/// Capacitor 8 registers app-local plugins via `bridge?.registerPluginInstance(_:)`
/// inside `capacitorDidLoad()` (npm plugins are discovered automatically).
class MainViewController: CAPBridgeViewController {
    override open func capacitorDidLoad() {
        bridge?.registerPluginInstance(StoreKitPlugin())
        bridge?.registerPluginInstance(GameCenterPlugin())
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        // No rubber-band bounce / zoom on the game canvas; inner panels still scroll.
        webView?.scrollView.bounces = false
        webView?.scrollView.alwaysBounceVertical = false
        webView?.scrollView.contentInsetAdjustmentBehavior = .never
        webView?.allowsBackForwardNavigationGestures = false
        let bg = UIColor(red: 0x1a / 255.0, green: 0x1a / 255.0, blue: 0x22 / 255.0, alpha: 1)
        view.backgroundColor = bg
        webView?.backgroundColor = bg
        webView?.isOpaque = false
    }

    override var preferredStatusBarStyle: UIStatusBarStyle { .lightContent }
    override var supportedInterfaceOrientations: UIInterfaceOrientationMask { .portrait }
    override var preferredInterfaceOrientationForPresentation: UIInterfaceOrientation { .portrait }
}
