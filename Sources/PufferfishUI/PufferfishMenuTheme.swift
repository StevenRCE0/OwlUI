import SwiftUI

/// How a pull-down menu shows its selection.
public enum PufferfishMenuTheme: Sendable, Equatable {
    /// A strip of light below the selected item, which glows over it.
    case edgeLight
    /// A strip of light that goes through the middle of the selected item, like in Sailfish.
    case centreLight
    /// A block behind the selected item.
    case block(PufferfishSelectionShape = .capsule())
    /// A thin red line that goes through the middle of the selected item. There's no glow or shadow.
    case minimal
}

/// The shape of a block behind an item. The padding is between the block and the item's own area,
/// which is as wide as the menu.
public enum PufferfishSelectionShape: Sendable, Equatable {
    case capsule(horizontalPadding: CGFloat = 16, verticalPadding: CGFloat = 4)
    case roundedRectangle(cornerRadius: CGFloat = 12, horizontalPadding: CGFloat = 16, verticalPadding: CGFloat = 4)
}

extension View {
    /// Sets the look of the pull-down menus in this view.
    ///
    /// Apply it after `pufferfishPullDownMenu(isBusy:allowsLockOpen:container:content:)`, or further out,
    /// for every menu in there.
    public func pufferfishMenuTheme(_ theme: PufferfishMenuTheme) -> some View {
        environment(\.pufferfishMenuTheme, theme)
    }

    #if os(iOS)
    /// Makes the pull-down menus in this view black, and gives the content below them rounded corners
    /// that match the display's.
    ///
    /// It works with every theme. Replace the black with `pufferfishMenuBackground(_:colorScheme:)`. Apply it after `pufferfishPullDownMenu(isBusy:allowsLockOpen:container:content:)`,
    /// or further out, for every menu in there.
    public func pufferfishMenuConcentric(_ isConcentric: Bool = true) -> some View {
        environment(\.pufferfishMenuIsConcentric, isConcentric)
    }
    #endif
}

extension EnvironmentValues {
    @Entry var pufferfishMenuTheme = PufferfishMenuTheme.edgeLight
    @Entry var pufferfishMenuIsConcentric = false
}
