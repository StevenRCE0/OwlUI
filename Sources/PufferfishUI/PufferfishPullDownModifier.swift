#if os(iOS)
import OwlShapes
#endif
import SwiftUI

/// What a pull-down menu is attached to.
public enum PufferfishContainerMode: Sendable, Equatable {
    /// Goes by what's under the finger or pointer: `scrollable` over a scroll view, `static` anywhere else.
    case automatic
    /// Pulls have to start over a scroll view, while it's at its top.
    case scrollable
    /// Pulls can start anywhere. Scroll views in the content don't get to scroll up.
    case `static`
}

extension View {
    /// Adds a Sailfish pull-down menu to the top of this view.
    ///
    /// Pull down to reveal the menu, and let go to choose the item that's highlighted. A flick, or a pull
    /// past the last item, keeps the menu open to choose from. So does clicking the light at the top.
    ///
    /// Apply it to a `ScrollView`, a `List`, or a page that doesn't scroll. Don't combine it with
    /// `refreshable(action:)`, since both are pulled from the top. Add a refresh item and set `isBusy` instead.
    ///
    /// On iOS, the light is at the very top of the screen, and the menu covers the navigation bar on its way
    /// to the content.
    /// On macOS, both are below the toolbar, which has the window's own buttons.
    /// The menu doesn't scroll, so keep it short enough to fit the view.
    ///
    /// Change its look with `pufferfishMenuTheme(_:)`, and on iOS with `pufferfishMenuConcentric(_:)`.
    /// Change what's behind it with `pufferfishMenuBackground(_:colorScheme:)`.
    /// Change what's at the top with `pufferfishMenuIndicator(_:tint:)`.
    ///
    /// - Parameters:
    ///   - isBusy: Makes the light at the top pulse.
    ///   - allowsLockOpen: Whether pulling can keep the menu open. It never does with a single item.
    ///   - container: Where pulls can start.
    ///   - content: The items and labels, from top to bottom. The first is the easiest to reach.
    public func pufferfishPullDownMenu(
        isBusy: Bool = false,
        allowsLockOpen: Bool = true,
        container: PufferfishContainerMode = .automatic,
        @PufferfishMenuBuilder content: () -> [PufferfishEntry]
    ) -> some View {
        modifier(PufferfishPullDownModifier(
            entries: content(), isBusy: isBusy, allowsLockOpen: allowsLockOpen, container: container
        ))
    }
}

private struct PufferfishPullDownModifier: ViewModifier {
    let entries: [PufferfishEntry]
    let isBusy: Bool
    let allowsLockOpen: Bool
    let container: PufferfishContainerMode

    @State private var model = PufferfishMenuModel()
    /// The top corner radius of the display, window, or other container.
    @State private var containerRadius: CGFloat = 0
    @Environment(\.pufferfishMenuIsConcentric) private var isConcentric
    @ScaledMetric(relativeTo: .title3) private var itemHeight = PufferfishMetrics.itemHeight
    @ScaledMetric(relativeTo: .footnote) private var labelHeight = PufferfishMetrics.labelHeight
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        // Moves the menu and the content in step, though they can be in different hosting views.
        PufferfishEdgeReader(edge: model.revealedHeight) { revealedHeight in
            let edge = PufferfishMenuLayout.edge(revealing: revealedHeight, below: model.topInset)
            content
                .accessibilityActions {
                    ForEach(items) { item in
                        Button(item.label.title, action: item.action)
                    }
                }
                .accessibilityHidden(model.isOpen)
                .overlay {
                    if model.isOpen || model.confirmingID != nil {
                        // Gone at once, so it doesn't catch taps on the content while the menu closes.
                        closeArea.transition(.identity)
                    }
                }
                // With `offset(y:)`, a large title would be gone until the menu has closed.
                .transformEffect(CGAffineTransform(translationX: 0, y: max(0, edge - (model.covered?.height ?? 0))))
                #if os(macOS)
                .clipShape(PufferfishBottomClip())
                #endif
                .overlay(alignment: .top) {
                    // Unless they're above the toolbar.
                    if !entries.isEmpty, model.covered?.hasToolbar == false {
                        menuWithHint(edge: edge).padding(.top, -model.topInset)
                    }
                }
                #if os(iOS)
                .contentShape(.rect)
                .gesture(pull(isEnabled: !entries.isEmpty))
                .background { if !entries.isEmpty { toolbarCover(edge: edge) } }
                .background {
                    if isConcentric {
                        Color.clear
                            .onGeometryChange(for: CGFloat.self) { $0.concentricRadius(.top) } action: {
                                containerRadius = $0
                            }
                            .ignoresSafeArea()
                    }
                }
                #else
                .background {
                    PufferfishPullBridge(
                        container: container, isEnabled: !entries.isEmpty, isOpen: model.isOpen, send: send
                    )
                }
                #endif
        }
        .onChange(of: descriptors, initial: true) { update() }
        .onChange(of: allowsLockOpen) { update() }
        .onChange(of: reduceMotion, initial: true) { model.reducesMotion = reduceMotion }
        .onDisappear(perform: model.reset)
    }

    private func menuWithHint(edge: CGFloat) -> some View {
        ZStack(alignment: .top) {
            // Below the menu, which covers it on the way down.
            hint
            menu(edge: edge)
        }
    }

    private var cornerRadius: CGFloat? { isConcentric ? containerRadius : nil }

    private func menu(edge: CGFloat) -> some View {
        PufferfishPullDownView(
            entries: entries,
            layout: PufferfishMenuLayout(entries: descriptors),
            highlightedID: model.state.highlightedID,
            confirmingID: model.confirmingID,
            focus: model.state.focus,
            pullOffset: model.pullOffset,
            locksOpen: model.state.locksOpen,
            topInset: model.topInset,
            edge: edge,
            cornerRadius: cornerRadius,
            isOpen: model.isOpen,
            isVisible: model.isVisible,
            send: send
        )
    }

    #if os(iOS)
    private func pull(isEnabled: Bool) -> PufferfishPullGesture {
        PufferfishPullGesture(container: container, isEnabled: isEnabled, isOpen: model.isOpen, send: send)
    }

    private func toolbarCover(edge: CGFloat) -> some View {
        PufferfishToolbarCover(
            touchHeight: model.isOpen || model.confirmingID != nil ? model.topInset + model.state.layout.height
                : model.isVisible ? 0 : model.topInset + PufferfishMetrics.hintHeight,
            yieldsToButtons: !model.isVisible,
            menuHeight: model.state.layout.height + (cornerRadius ?? 0)
        ) {
            model.covered = $0
        } menu: {
            menuWithHint(edge: edge).gesture(pull(isEnabled: model.isOpen))
        }
    }
    #endif

    private var hint: some View {
        PufferfishHint(isBusy: isBusy, topInset: model.topInset, cornerRadius: cornerRadius) {
            send(.indicatorTapped)
        }
        .allowsHitTesting(model.state.phase == .idle)
        .accessibilityHidden(model.isOpen)
    }

    private var closeArea: some View {
        Color.clear
            .contentShape(.rect)
            .onTapGesture { send(.outsideTapped) }
            .accessibilityHidden(true)
    }

    /// The items that can be chosen.
    private var items: [PufferfishMenuItem] {
        entries.compactMap(\.item).filter(\.isEnabled)
    }

    private var descriptors: [PufferfishEntryDescriptor] {
        entries.map { entry in
            switch entry {
            case .item(let item):
                PufferfishEntryDescriptor(
                    id: item.id, height: itemHeight,
                    isSelectable: item.isEnabled, closesImmediately: item.closesImmediately
                )
            case .label(let label):
                PufferfishEntryDescriptor(id: label.id, height: labelHeight, isSelectable: false)
            }
        }
    }

    private func update() {
        model.update(descriptors, allowsLockOpen: allowsLockOpen)
    }

    private func send(_ event: PufferfishInputEvent) {
        model.send(event, entries: entries)
    }
}

#if os(macOS)
/// Keeps content that the menu pushed down out of whatever is below the view, and leaves the other edges alone.
private struct PufferfishBottomClip: Shape {
    func path(in rect: CGRect) -> Path {
        let reach: CGFloat = 10_000
        return Path(CGRect(
            x: rect.minX - reach, y: rect.minY - reach, width: rect.width + 2 * reach, height: rect.height + reach
        ))
    }
}
#endif
