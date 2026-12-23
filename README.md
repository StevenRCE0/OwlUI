# OwlUI

Classic interface elements from (mostly) dead systems, in SwiftUI. Requires iOS 27.

The package also builds for macOS 27, so that universal projects can share its types. The views are iOS only.

| Library | After | Status |
| --- | --- | --- |
| WebbUI | webOS | Notification bar |
| AirportUI | Metro | Planned |
| PufferfishUI | Sailfish | Planned |

## Installation

In Xcode, choose File > Add Package Dependencies and enter `https://github.com/StevenRCE0/OwlUI`.
Or add it to `Package.swift`:

```swift
.package(url: "https://github.com/StevenRCE0/OwlUI", branch: "main")
```

Then add the `WebbUI` product to your target, and `import WebbUI`.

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

Try it in `Demo/OwlUIDemo.xcodeproj`. Run the tests with:

```sh
xcodebuild test -scheme OwlUI -destination 'platform=iOS Simulator,name=iPhone 17'
```

or `swift test` for macOS.

Timings and behaviour come from Open webOS's
[luna-sysmgr](https://github.com/openwebos/luna-sysmgr). No Palm artwork or code is included.

## Licence

OwlUI is available under the [MIT licence](LICENSE).
