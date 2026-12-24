#if os(iOS)
import SwiftUI

/// Draws a menu above the navigation bar, which SwiftUI keeps on top of everything inside its stack.
///
/// Put it behind the content that the menu belongs to. It stays invisible there, and adds the menu to the
/// navigation controller's view if the content starts right below the bar.
struct PufferfishToolbarCover<Menu: View>: UIViewControllerRepresentable {
    /// How far down the menu catches touches.
    let touchHeight: CGFloat
    /// Whether the bar's own buttons get touches before the menu does.
    let yieldsToButtons: Bool
    let menuHeight: CGFloat
    let onChange: (PufferfishCoveredArea) -> Void
    @ViewBuilder let menu: Menu

    func makeCoordinator() -> PufferfishCoverContent<Menu> { PufferfishCoverContent() }

    func makeUIViewController(context: Context) -> PufferfishToolbarCoverController {
        let configuration = UIHostingConfiguration { PufferfishCoveringMenu(content: context.coordinator) }
            .margins(.all, 0)
            .minSize(width: 0, height: 0)
        return PufferfishToolbarCoverController(
            cover: PufferfishToolbarCoverView(content: configuration.makeContentView())
        )
    }

    func updateUIViewController(_ controller: PufferfishToolbarCoverController, context: Context) {
        controller.onChange = onChange
        controller.menuHeight = menuHeight
        controller.cover.touchHeight = touchHeight
        controller.cover.yieldsToButtons = yieldsToButtons
        context.coordinator.menu = menu
        context.coordinator.environment = context.environment
        controller.view.setNeedsLayout()
    }

    static func dismantleUIViewController(
        _ controller: PufferfishToolbarCoverController, coordinator: PufferfishCoverContent<Menu>
    ) {
        controller.cover.removeFromSuperview()
    }
}

/// Passes updates to the menu. Replacing the hosted view instead would end its animations.
@MainActor @Observable
final class PufferfishCoverContent<Menu: View> {
    var menu: Menu?
    /// The navigation controller is outside of the one that the menu belongs to.
    var environment: EnvironmentValues?
}

private struct PufferfishCoveringMenu<Menu: View>: View {
    let content: PufferfishCoverContent<Menu>

    var body: some View {
        if let environment = content.environment {
            content.menu
                .environment(\.self, environment)
                .ignoresSafeArea()
        }
    }
}

/// Follows the content, to place the menu above it, and its screen, to come and go with that.
final class PufferfishToolbarCoverController: UIViewController {
    let cover: PufferfishToolbarCoverView
    var menuHeight: CGFloat = 0
    var onChange: (PufferfishCoveredArea) -> Void = { _ in }
    private var covered: PufferfishCoveredArea?

    init(cover: PufferfishToolbarCoverView) {
        self.cover = cover
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .clear
        view.isUserInteractionEnabled = false
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        cover.alpha = 0
        fadeCover(to: 1)
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        fadeCover(to: 0)
    }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        cover.removeFromSuperview()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        guard view.window != nil else { return }
        let covered = placeCover()
        guard covered != self.covered else { return }
        self.covered = covered
        // Not during an update of the view that this changes.
        Task { onChange(covered) }
    }

    /// Along with a push or pop, which can still be cancelled.
    private func fadeCover(to alpha: CGFloat) {
        guard let transitionCoordinator else {
            cover.alpha = alpha
            return
        }
        transitionCoordinator.animate { [cover] _ in
            cover.alpha = alpha
        } completion: { [cover] context in
            if context.isCancelled { cover.alpha = 1 - alpha }
        }
    }

    private func placeCover() -> PufferfishCoveredArea {
        guard let navigationController, !navigationController.isNavigationBarHidden,
              let container = navigationController.view else {
            cover.removeFromSuperview()
            return coveredWithoutToolbar
        }
        let bar = navigationController.navigationBar
        let topInset = container.safeAreaInsets.top
        let contentTop = view.convert(view.bounds, to: container).minY
        let barBottom = bar.convert(bar.bounds, to: container).maxY
        guard contentTop > topInset, contentTop <= barBottom + PufferfishMetrics.topTolerance else {
            cover.removeFromSuperview()
            return coveredWithoutToolbar
        }
        if cover.superview != container { container.addSubview(cover) }
        cover.navigationBar = bar
        cover.frame = CGRect(
            x: 0, y: 0, width: container.bounds.width,
            height: topInset + menuHeight + PufferfishMetrics.maximumOvershoot
        )
        return PufferfishCoveredArea(topInset: topInset, height: contentTop, hasToolbar: true)
    }

    /// Just the status bar, if the content starts right below that.
    private var coveredWithoutToolbar: PufferfishCoveredArea {
        var root: UIViewController = self
        while let parent = root.parent { root = parent }
        let contentTop = view.convert(view.bounds, to: root.view).minY
        guard abs(contentTop - root.view.safeAreaInsets.top) <= PufferfishMetrics.topTolerance else {
            return PufferfishCoveredArea()
        }
        return PufferfishCoveredArea(topInset: contentTop, height: contentTop)
    }
}

final class PufferfishToolbarCoverView: UIView {
    var touchHeight: CGFloat = 0
    var yieldsToButtons = false
    weak var navigationBar: UINavigationBar?

    init(content: UIView) {
        super.init(frame: .zero)
        content.backgroundColor = .clear
        content.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        addSubview(content)
        clipsToBounds = true
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    override func point(inside point: CGPoint, with event: UIEvent?) -> Bool {
        guard super.point(inside: point, with: event), point.y < touchHeight else { return false }
        return !yieldsToButtons || !isOverButton(point, with: event)
    }

    /// The parts of a bar that aren't buttons are as wide as the bar.
    private func isOverButton(_ point: CGPoint, with event: UIEvent?) -> Bool {
        guard let navigationBar,
              let hit = navigationBar.hitTest(convert(point, to: navigationBar), with: event) else { return false }
        return hit.bounds.width < navigationBar.bounds.width / 2
    }
}
#endif
