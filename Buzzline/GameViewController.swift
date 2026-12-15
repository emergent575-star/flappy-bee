import UIKit
import SpriteKit

final class GameViewController: UIViewController {
    private var skView: SKView {
        if let v = view as? SKView { return v }
        let v = SKView(frame: view.bounds)
        view = v
        return v
    }

    override func loadView() {
        view = SKView()
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        skView.ignoresSiblingOrder = false  // draw in tree order: simple, predictable layering
        skView.preferredFramesPerSecond = 120   // smooth on ProMotion, physics is dt-based
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        guard skView.scene == nil, view.bounds.height > 0 else { return }
        // Fixed logical height, width follows the device's aspect ratio,
        // so every iPhone shows the full play field without cropping.
        let bounds = view.bounds.size
        let height: CGFloat = 844
        let width = (height * bounds.width / bounds.height).rounded()
        let scene = GameScene(size: CGSize(width: width, height: height))
        scene.scaleMode = .aspectFit
        skView.presentScene(scene)
    }

    override var prefersStatusBarHidden: Bool { true }
    override var prefersHomeIndicatorAutoHidden: Bool { true }
    override var preferredScreenEdgesDeferringSystemGestures: UIRectEdge { .bottom }
    override var supportedInterfaceOrientations: UIInterfaceOrientationMask { .portrait }
}
