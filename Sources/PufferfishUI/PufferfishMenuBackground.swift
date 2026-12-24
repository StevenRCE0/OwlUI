import SwiftUI

/// What's behind the entries of a pull-down menu.
public struct PufferfishMenuBackground {
    /// Nil for the standard background.
    let content: (@MainActor () -> AnyView)?

    /// The view's own background, or black when the menu is concentric.
    public static var automatic: Self { Self(content: nil) }

    /// A colour, gradient, material, or other style.
    public static func style(_ style: some ShapeStyle) -> Self {
        custom { Rectangle().fill(style) }
    }

    /// Your own view. It's as large as the open menu, status bar included, and stays in place while a pull reveals it.
    public static func custom(@ViewBuilder _ content: @escaping @MainActor () -> some View) -> Self {
        Self { AnyView(content()) }
    }
}

extension View {
    /// Sets what's behind the entries of the pull-down menus in this view.
    ///
    /// It works with every theme, and with `pufferfishMenuConcentric(_:)`. Apply it after
    /// `pufferfishPullDownMenu(isBusy:allowsLockOpen:container:content:)`, or further out, for every menu in there.
    ///
    /// - Parameter colorScheme: Pass `dark` for light text on a dark background, or the other way around.
    ///   Without one, it's the view's, or dark on the black of a concentric menu.
    public func pufferfishMenuBackground(
        _ background: PufferfishMenuBackground, colorScheme: ColorScheme? = nil
    ) -> some View {
        environment(\.pufferfishMenuBackground, background)
            .environment(\.pufferfishMenuColorScheme, colorScheme)
    }
}

extension EnvironmentValues {
    @Entry var pufferfishMenuBackground = PufferfishMenuBackground.automatic
    @Entry var pufferfishMenuColorScheme: ColorScheme?
}
