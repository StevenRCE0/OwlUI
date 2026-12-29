# OwlUI

Classic interface elements from (mostly) dead systems, in SwiftUI. Requires iOS 27 or macOS 27.

PufferfishUI works on both iOS and macOS 27. WebbUI also builds for macOS, so that universal projects can
share its types, but its views are iOS only.

| Library | After | Status |
| --- | --- | --- |
| WebbUI | webOS | Notification bar |
| AirportUI | Metro | Planned |
| PufferfishUI | Sailfish | Pull-down menu |

## Installation

In Xcode, choose File > Add Package Dependencies and enter `https://github.com/StevenRCE0/OwlUI`.
Or add it to `Package.swift`:

```swift
.package(url: "https://github.com/StevenRCE0/OwlUI", branch: "main")
```

Then add the `WebbUI` or `PufferfishUI` product to your target, and import it.

## WebbUI notification bar

<img src="Docs/webb-notification-bar.png" width="480" alt="The notification bar collapsed and expanded on an iPhone">

```swift
@State private var notifications = WebbNotificationCentre()

RootView()
    .webbNotificationBar(notifications)
```

```swift
@Environment(WebbNotificationCentre.self) private var notifications

notifications.post(
    WebbNotification(
        title: "Missed call", message: "Navit Kapadia",
        icon: Image(systemName: "phone.fill"), tint: .red,
        actions: [.init("Call Back", icon: Image(systemName: "phone.fill")) { call() }]
    ) { openRecents() }
)
```

Tapping or dragging the bar expands it. The notification that was tapped stays at the bottom while
newer ones arrive above it, so double-tapping the bar always opens the one you saw. Swipe a row either way to dismiss it.

Opening the bar is felt twice, as a finger comes down on it and as it lets go, and a row once it has been
dragged far enough to dismiss. Change any of these haptics, leave one out, or pass `.none`:

```swift
.webbNotificationBar(notifications, haptics: .init(press: nil, dismiss: .impact(weight: .heavy)))
```

Icons are monochrome while the bar is collapsed. Set `collapsedTint` to give one a colour there too.

Notifications with the same `groupID` share an icon with a count, and stack up in one row that says how
many more there are. Tapping the stack unfolds it, the arrow that replaces its icon folds it again,
and swiping it away dismisses all of it.

```swift
WebbNotification(
    title: "Edward", message: "Lunch at noon?",
    icon: Image(systemName: "bubble.left.fill"), groupID: "edward"
)
```

A source that keeps track of its own events can post a single notification and register its number
instead. Reading from an `@Observable` model keeps the number current without posting again.

```swift
notifications.registerCount(forGroup: "email") { mailbox.unreadCount }
```

Tags don't change how notifications look, but let you dismiss several of them at once, or hide them
while a view already shows what they're about. Here, the chat takes over from the notification of an
ongoing call, which comes back when the chat is closed.

```swift
extension WebbNotificationTag {
    static func call(with person: Person) -> Self { "call-\(person.id)" }
}

WebbNotification(
    title: person.name, message: "Ongoing call", icon: Image(systemName: "phone.fill"),
    tags: [.call(with: person)], isPersistent: true
)

ChatView(person: person)
    .webbNotificationsSuppressed(tagged: [.call(with: person)])

notifications.dismiss(tag: .call(with: person))
```

Outside a view, use `suppress(tag:)` and `unsuppress(tag:)`. Hidden notifications can still be updated
and dismissed, and come back without a banner. `notifications` leaves them out, and `allNotifications`
includes them.

A notification can also draw its own row. The icon, title and message are still used by the
collapsed bar and VoiceOver.

<img src="Docs/webb-custom-notification.png" width="330" alt="A tea timer with a countdown and its own button, below a standard notification">

```swift
WebbNotification(
    title: "Tea", message: "Steeping", icon: Image(systemName: "timer"),
    action: { openTimer() }
) {
    TeaTimerRow(timer: timer)
}
```

- The row grows to fit the view, which fills it from edge to edge.
- Buttons inside the view work, and a tap anywhere else runs `action`.
- `ConcentricRectangle` nests in the row's corners.
- Read from an `@Observable` model to keep the view current.

On macOS, `WebbNotification`, `WebbNotificationTag` and `WebbNotificationCentre` are available.
`webbNotificationBar(_:)` and `webbNotificationsSuppressed(tagged:)` aren't, so put them inside `#if os(iOS)`.
To show the same notifications in a panel of your own, list `allNotifications`, and draw each one's
`content` if it has any. An action's `tint` is there for the panel to use too.

Timings and behaviour come from Open webOS's
[luna-sysmgr](https://github.com/openwebos/luna-sysmgr). No Palm artwork or code is included.

## PufferfishUI pull-down menu

<img src="Docs/pufferfish-pull-down-menu.png" width="330" alt="A menu pulled down over the toolbar, with light on its second item">
<img src="Docs/pufferfish-concentric.png" width="330" alt="The same menu in black, with light through its second item and rounded corners on the content below">

```swift
List(notes) { NoteRow($0) }
    .pufferfishPullDownMenu(isBusy: isSyncing) {
        PufferfishMenuItem("Refresh", systemImage: "arrow.clockwise") { sync() }
        PufferfishMenuLabel("Workspace")
        PufferfishMenuItem("Clear Cache", systemImage: "trash", role: .destructive) { clearCache() }
            .disabled(isCacheEmpty)
    }
```

Pull down, and let go to choose the item that's highlighted. A flick, or a pull past the last item, keeps
the menu open to choose from. So does tapping just below the status bar, or clicking the light on a Mac.
The light pulses while `isBusy` is true.

On iOS, the light is at the very top of the screen, and the menu covers the navigation bar before it pushes
the content down. On macOS, both are below the toolbar, which has the window's own buttons.

Themes change how the selection looks, and on iOS, a black background can round the content's top corners to match
the display's. They work together, and on a whole app at once:

```swift
NavigationStack { … }
    .pufferfishMenuTheme(.block(.roundedRectangle(cornerRadius: 12, horizontalPadding: 8, verticalPadding: 2)))
    .pufferfishMenuConcentric() // iOS only
```

| Theme | Selection |
| --- | --- |
| `.edgeLight` | Light below the item, glowing over it. The default. |
| `.centreLight` | Light through the middle of the item, like in Sailfish |
| `.block(_:)` | A `.capsule` or `.roundedRectangle` behind the item, with padding |
| `.minimal` | A thin red line through the middle of the item |

The background can be any colour, material or view, with or without the concentric corners:

```swift
.pufferfishMenuBackground(.style(.indigo), colorScheme: .dark) // for light text
.pufferfishMenuBackground(.custom { Image(.waves).resizable().scaledToFill() })
```

The indicator at the top can be changed as well, to a `.glow`, a `.line`, a `.custom` view, or `.hidden`:

```swift
.pufferfishMenuIndicator(.line(thickness: 2), tint: .orange)
```

On a Mac, pull with two fingers on a trackpad, or click the light. The arrow keys, Return, Space and Escape
work while the menu is open. A mouse's wheel never opens it.

- Pulls have to start at the top of a scroll view, and momentum doesn't count. On a page that doesn't scroll,
  they can start anywhere. Pass `container:` if the automatic choice is wrong.
- Don't combine it with `refreshable(action:)`. Add a refresh item and set `isBusy` instead.
- The menu doesn't scroll, so keep it short.
- Give items an `id` if others before them come and go while the menu is open.
- The selection takes the tint, or red for destructive items and in the minimal theme. It follows pulls and the arrow keys, not the pointer.
- During a pull, everything but the selection is dimmed. Once the menu stays open, nothing is.
- `closesImmediately` skips the closing animation, for actions that leave the page, and `allowsLockOpen: false` never keeps the menu open after a pull.
- VoiceOver offers the items as actions on the content.

## Demo and tests

Try it in `Demo/OwlUIDemo.xcodeproj`. Run the tests with:

```sh
xcodebuild test -scheme OwlUI-Package -destination 'platform=iOS Simulator,name=iPhone 17'
```

or `swift test` for macOS.

## Licence

OwlUI is available under the [MIT licence](LICENSE).
