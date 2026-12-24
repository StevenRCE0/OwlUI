import PufferfishUI
import SwiftUI

struct PullDownMenuDemo: View {
    private enum Container: String, CaseIterable {
        case list = "List"
        case page = "Page"
    }

    private enum Theme: String, CaseIterable {
        case edgeLight = "Edge Light"
        case centreLight = "Centre Light"
        case block = "Block"
        case minimal = "Minimal"
    }

    private enum Tint: String, CaseIterable {
        case grey = "Grey"
        case blue = "Blue"
        case orange = "Orange"

        var colour: Color {
            switch self {
            case .grey: .gray
            case .blue: .blue
            case .orange: .orange
            }
        }
    }

    private enum Background: String, CaseIterable {
        case automatic = "Automatic"
        case indigo = "Indigo"
        case material = "Material"
        case view = "Custom View"

        var value: PufferfishMenuBackground {
            switch self {
            case .automatic: .automatic
            case .indigo: .style(.indigo)
            case .material: .style(.regularMaterial)
            case .view: .custom {
                MeshGradient(
                    width: 2, height: 3,
                    points: [[0, 0], [1, 0], [0, 0.4], [1, 0.7], [0, 1], [1, 1]],
                    colors: [.black, .indigo, .indigo, .purple, .purple, .pink]
                )
            }
            }
        }

        var colorScheme: ColorScheme? {
            switch self {
            case .automatic, .material: nil
            case .indigo, .view: .dark
            }
        }
    }

    private enum TopIndicator: String, CaseIterable {
        case automatic = "Automatic"
        case wideGlow = "Wide Glow"
        case line = "Line"
        case custom = "Custom"
        case hidden = "Hidden"

        var value: PufferfishMenuIndicator {
            switch self {
            case .automatic: .automatic
            case .wideGlow: .glow(thickness: 3, spread: 40)
            case .line: .line(thickness: 2)
            case .custom: .custom {
                LinearGradient(colors: [.pink, .orange, .yellow], startPoint: .leading, endPoint: .trailing)
                    .frame(height: 4)
            }
            case .hidden: .hidden
            }
        }
    }

    @State private var container = Container.list
    @State private var background = Background.automatic
    @State private var topIndicator = TopIndicator.automatic
    @State private var theme = Theme.edgeLight
    @State private var tint = Tint.grey
    @State private var isCapsule = true
    @State private var cornerRadius: CGFloat = 12
    @State private var horizontalPadding: CGFloat = 16
    @State private var verticalPadding: CGFloat = 4
    @State private var isConcentric = false
    @State private var allowsLockOpen = true
    @State private var lastChosen = "Nothing yet"
    @State private var isSyncing = false
    @State private var canArchive = false

    var body: some View {
        Group {
            switch container {
            case .list: list
            case .page: page
            }
        }
        .pufferfishMenuTheme(menuTheme)
        .pufferfishMenuBackground(background.value, colorScheme: background.colorScheme)
        .pufferfishMenuIndicator(topIndicator.value)
        #if os(iOS)
        .pufferfishMenuConcentric(isConcentric)
        #endif
        .tint(tint.colour)
        .navigationTitle("Pull-Down Menu")
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .toolbar {
            Picker("Container", selection: $container) {
                ForEach(Container.allCases, id: \.self) { Text($0.rawValue) }
            }
            .pickerStyle(.segmented)
        }
    }

    private var list: some View {
        List {
            LabeledContent("Last chosen", value: lastChosen)
            Toggle("Can archive", isOn: $canArchive).tint(nil)
            options
            ForEach(1..<40) { Text("Row \($0)") }
        }
        .pufferfishPullDownMenu(isBusy: isSyncing, allowsLockOpen: allowsLockOpen) {
            PufferfishMenuItem("Refresh", action: sync)
            PufferfishMenuItem("New Note") { lastChosen = "New Note" }
            PufferfishMenuLabel("Workspace")
            PufferfishMenuItem("Archive All") { lastChosen = "Archive All" }
                .disabled(!canArchive)
            PufferfishMenuItem("Clear Cache", role: .destructive) {
                lastChosen = "Clear Cache"
            }
        }
    }

    private var options: some View {
        Section("Options") {
            Picker("Theme", selection: $theme) {
                ForEach(Theme.allCases, id: \.self) { Text($0.rawValue) }
            }
            if theme == .block {
                Toggle("Capsule", isOn: $isCapsule).tint(nil)
                if !isCapsule {
                    Stepper("Corner radius: \(Int(cornerRadius))", value: $cornerRadius, in: 0...26, step: 2)
                }
                Stepper("Horizontal padding: \(Int(horizontalPadding))", value: $horizontalPadding, in: 0...80, step: 4)
                Stepper("Vertical padding: \(Int(verticalPadding))", value: $verticalPadding, in: 0...12)
            }
            Picker("Tint", selection: $tint) {
                ForEach(Tint.allCases, id: \.self) { Text($0.rawValue) }
            }
            Picker("Background", selection: $background) {
                ForEach(Background.allCases, id: \.self) { Text($0.rawValue) }
            }
            Picker("Top indicator", selection: $topIndicator) {
                ForEach(TopIndicator.allCases, id: \.self) { Text($0.rawValue) }
            }
            #if os(iOS)
            Toggle("Concentric", isOn: $isConcentric).tint(nil)
            #endif
            Toggle("A long pull keeps it open", isOn: $allowsLockOpen).tint(nil)
        }
    }

    private var menuTheme: PufferfishMenuTheme {
        switch theme {
        case .edgeLight: .edgeLight
        case .centreLight: .centreLight
        case .block where isCapsule:
            .block(.capsule(horizontalPadding: horizontalPadding, verticalPadding: verticalPadding))
        case .block:
            .block(.roundedRectangle(
                cornerRadius: cornerRadius, horizontalPadding: horizontalPadding, verticalPadding: verticalPadding
            ))
        case .minimal: .minimal
        }
    }

    private var page: some View {
        ContentUnavailableView(lastChosen, systemImage: "arrow.down", description: Text("Pull down from anywhere"))
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .pufferfishPullDownMenu {
                PufferfishMenuItem("Share") { lastChosen = "Share" }
            }
    }

    private func sync() {
        lastChosen = "Refresh"
        isSyncing = true
        Task {
            try? await Task.sleep(for: .seconds(4))
            isSyncing = false
        }
    }
}
