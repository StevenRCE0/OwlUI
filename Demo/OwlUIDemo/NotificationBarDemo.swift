import SwiftUI
import WebbUI

struct NotificationBarDemo: View {
    @Environment(WebbNotificationCentre.self) private var notifications
    @State private var text = "Lunch at noon?"
    @State private var mailbox = Mailbox()
    @State private var lastOpened = "Nothing yet"
    @State private var callStart: Date?
    @State private var isChatOpen = false

    var body: some View {
        NavigationStack {
            Form {
                Section("PufferfishUI") {
                    NavigationLink("Pull-Down Menu") { PullDownMenuDemo() }
                }
                Section("Post") {
                    Button("Email", systemImage: "envelope.fill", action: postEmail)
                    Button("Missed Call", systemImage: "phone.arrow.down.left.fill") {
                        post("Missed call", "Navit Kapadia", "phone.arrow.down.left.fill", .red, group: "calls", actions: [
                            .init("Message", icon: Image(systemName: "bubble.left.fill")) {
                                lastOpened = "Message Navit"
                            },
                            .init("Call Back", icon: Image(systemName: "phone.fill")) { lastOpened = "Call Navit" },
                        ])
                    }
                    Button("Calendar", systemImage: "calendar") {
                        post("Design review", "3:00 PM, Room 4", "calendar", .orange)
                    }
                    Button("Now Playing (persistent)", systemImage: "music.note") {
                        post(
                            "Clair de Lune", "Claude Debussy", "music.note", .pink,
                            id: "music", isPersistent: true, actions: musicActions(isPlaying: true)
                        )
                    }
                    Button("Tea Timer (custom view)", systemImage: "timer", action: postTimer)
                    Button("Ongoing Call (hidden in chat)", systemImage: "phone.fill", action: startCall)
                    HStack {
                        TextField("Message", text: $text)
                        Button("Send") {
                            post("Edward", text, "bubble.left.fill", .green, group: "edward", tags: [.edward], actions: [
                                .init("Reply", icon: Image(systemName: "arrowshape.turn.up.left.fill")) {
                                    lastOpened = "Reply to Edward"
                                },
                            ])
                        }
                    }
                }
                Button("Chat with Edward") { isChatOpen = true }
                Section("Last opened") {
                    Text(lastOpened)
                }
                Button("Dismiss All", role: .destructive, action: notifications.dismissAll)
            }
            .navigationTitle("WebbUI")
            .navigationDestination(isPresented: $isChatOpen) {
                ChatView(callStart: callStart, startCall: startCall, endCall: endCall)
            }
            .onAppear {
                notifications.registerCount(forGroup: "email") { [mailbox] in mailbox.unreadCount }
            }
        }
    }

    private func postEmail() {
        mailbox.unreadCount += 1
        notifications.post(
            WebbNotification(
                id: "email", title: "Inbox", message: "Your Pre has shipped",
                icon: Image(systemName: "envelope.fill"), tint: .cyan, groupID: "email"
            ) {
                mailbox.unreadCount = 0
                lastOpened = "Inbox"
            }
        )
    }

    private func startCall() {
        callStart = .now
        notifications.post(
            WebbNotification(
                id: "call", title: "Edward", message: "Ongoing call", icon: Image(systemName: "phone.fill"),
                tint: .green, collapsedTint: .green, tags: [.edward], isPersistent: true,
                actions: [
                    .init("End Call", icon: Image(systemName: "phone.down.fill"), tint: .red, handler: endCall),
                ]
            ) { isChatOpen = true }
        )
    }

    private func endCall() {
        callStart = nil
        notifications.dismiss(id: "call")
    }

    private func postTimer() {
        let timer = TeaTimer()
        notifications.post(
            WebbNotification(
                id: "timer", title: "Tea", message: "Steeping", icon: Image(systemName: "timer"), tint: .yellow,
                action: { lastOpened = "Tea timer" }
            ) {
                TeaTimerRow(timer: timer)
            }
        )
    }

    private func musicActions(isPlaying: Bool) -> [WebbNotification.Action] {
        [
            .init(isPlaying ? "Pause" : "Play", icon: Image(systemName: isPlaying ? "pause.fill" : "play.fill")) {
                notifications.update(id: "music") { $0.actions = musicActions(isPlaying: !isPlaying) }
            },
            .init("Next", icon: Image(systemName: "forward.fill")) {
                notifications.update(id: "music") { $0.title = $0.title == "Rêverie" ? "Clair de Lune" : "Rêverie" }
            },
        ]
    }

    private func post(
        _ title: String, _ message: String, _ symbol: String, _ tint: Color,
        id: String = UUID().uuidString, group: String? = nil, tags: Set<WebbNotificationTag> = [],
        isPersistent: Bool = false,
        actions: [WebbNotification.Action] = []
    ) {
        notifications.post(
            WebbNotification(
                id: id, title: title, message: message, icon: Image(systemName: symbol),
                tint: tint, groupID: group, tags: tags, isPersistent: isPersistent, actions: actions
            ) { lastOpened = title }
        )
    }
}

extension WebbNotificationTag {
    fileprivate static let edward: Self = "edward"
}

/// Shows the call itself, so the notification bar doesn't have to while it's open.
private struct ChatView: View {
    let callStart: Date?
    let startCall: () -> Void
    let endCall: () -> Void

    var body: some View {
        Form {
            if let callStart {
                LabeledContent("On a call") { Text(callStart, style: .timer) }
                Button("End Call", role: .destructive, action: endCall)
            } else {
                Button("Call", action: startCall)
            }
        }
        .navigationTitle("Edward")
        #if os(iOS)
        .webbNotificationsSuppressed(tagged: [.edward])
        #endif
    }
}

/// Keeps its own count, and only ever has one notification.
@Observable
private final class Mailbox {
    var unreadCount = 0
}

@Observable
private final class TeaTimer {
    let start = Date.now
    var end = Date.now.addingTimeInterval(180)
}

/// Fills a notification's dashboard row with its own layout and controls.
private struct TeaTimerRow: View {
    let timer: TeaTimer

    var body: some View {
        VStack(spacing: 12) {
            HStack {
                Label("Tea", systemImage: "timer")
                    .font(.callout.bold())
                    .foregroundStyle(.yellow)
                Spacer()
                Text(timerInterval: timer.start...timer.end)
                    .font(.title.weight(.light).monospacedDigit())
                    .multilineTextAlignment(.trailing)
            }
            .padding(.horizontal, 10)
            ProgressView(timerInterval: timer.start...timer.end) {} currentValueLabel: {}
                .tint(.yellow)
                .padding(.horizontal, 10)
            Button {
                timer.end += 60
            } label: {
                Text("Add a Minute")
                    .font(.callout.weight(.semibold))
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .background(.yellow.opacity(0.25), in: ConcentricRectangle(corners: .concentric, isUniform: true))
            }
            .buttonStyle(.plain)
        }
        .padding(.top, 14)
        .padding([.horizontal, .bottom], 10)
    }
}
