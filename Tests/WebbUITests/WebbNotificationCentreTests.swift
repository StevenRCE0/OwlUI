import Foundation
import SwiftUI
import Testing
@testable import WebbUI

@MainActor
private final class Mailbox {
    var unread = 7
}

@MainActor
struct WebbNotificationCentreTests {
    private func make(short: Duration = .seconds(60), long: Duration = .seconds(60)) -> WebbNotificationCentre {
        WebbNotificationCentre(shortBanner: short, longBanner: long)
    }

    private func note(
        _ id: String, _ message: String = "", count: Int = 1, group: String? = nil,
        tags: Set<WebbNotificationTag> = [], isPersistent: Bool = false, action: (@MainActor () -> Void)? = nil
    ) -> WebbNotification {
        WebbNotification(
            id: id, title: id, message: message, icon: Image(systemName: "envelope"),
            count: count, groupID: group, tags: tags, isPersistent: isPersistent, action: action
        )
    }

    private func rowIDs(_ centre: WebbNotificationCentre) -> [String] {
        rows(centre).map(\.id)
    }

    /// Without the cards behind them.
    private func rows(_ centre: WebbNotificationCentre) -> [WebbDashboardItem] {
        centre.items.filter { !$0.isBehind }
    }

    private func waitUntil(_ condition: () -> Bool) async throws {
        for _ in 0..<500 where !condition() { try await Task.sleep(for: .milliseconds(10)) }
        #expect(condition())
    }

    @Test func postShowsBannerAndKeepsNotification() {
        let centre = make()
        #expect(centre.presentation == .empty)
        centre.post(note("a"))
        #expect(centre.banner?.notification.id == "a")
        #expect(centre.notifications.map(\.id) == ["a"])
        #expect(centre.presentation == .collapsed)
    }

    @Test func postingSameIDReplacesAndMovesToNewest() {
        let centre = make()
        centre.post(note("a", "old"))
        centre.post(note("b"))
        centre.post(note("a", "new"))
        #expect(centre.notifications.map(\.id) == ["b", "a"])
        #expect(centre.notifications.last?.message == "new")
    }

    @Test func bannerCollapsesToIcon() async throws {
        let centre = make(long: .milliseconds(20))
        centre.post(note("a"))
        try await waitUntil { centre.banner == nil }
        #expect(centre.notifications.count == 1)
        #expect(centre.presentation == .collapsed)
    }

    @Test func waitingBannerShortensTheCurrentOne() async throws {
        let centre = make(short: .milliseconds(20))
        centre.post(note("a"))
        centre.post(note("b"))
        #expect(centre.banner?.notification.id == "a")
        try await waitUntil { centre.banner?.notification.id == "b" }
    }

    @Test func expandingReplacesBanners() {
        let centre = make()
        centre.expand()
        #expect(centre.presentation == .empty)

        centre.post(note("a"))
        centre.expand()
        centre.post(note("b"))
        #expect(centre.presentation == .expanded)
        #expect(centre.banner == nil)
        #expect(centre.notifications.count == 2)
    }

    @Test func theTappedNotificationStaysAtTheBottom() {
        let centre = make()
        centre.post(note("a"))
        centre.post(note("b"))
        centre.expand()
        #expect(rowIDs(centre) == ["b", "a"])

        centre.post(note("c"))
        #expect(rowIDs(centre) == ["b", "c", "a"])
        #expect(centre.notifications.map(\.id) == ["a", "b", "c"])

        centre.activateBottomRow()
        #expect(centre.notifications.map(\.id) == ["b", "c"])
        #expect(centre.presentation == .collapsed)
    }

    @Test func aDragKeepsTheOrderItRevealed() {
        let centre = make()
        centre.post(note("a"))
        centre.pin()
        centre.dismiss(id: "a")
        centre.post(note("b"))
        centre.pin()
        centre.post(note("c"))
        centre.finishExpanding()
        #expect(rowIDs(centre) == ["c", "b"])
    }

    @Test func dismissingTheBottomRowPinsTheNextOne() {
        let centre = make()
        centre.post(note("a"))
        centre.post(note("b"))
        centre.expand()
        centre.dismiss(id: "a")
        centre.post(note("c"))
        #expect(rowIDs(centre) == ["c", "b"])
    }

    @Test func dismissingTheLastRowEmptiesTheBar() {
        let centre = make()
        centre.post(note("a"))
        centre.expand()
        centre.dismiss(id: "a")
        #expect(centre.presentation == .empty)
    }

    @Test func dismissingTheBannerShowsTheNextOne() {
        let centre = make()
        centre.post(note("a"))
        centre.post(note("b"))
        centre.dismiss(id: "a")
        #expect(centre.banner?.notification.id == "b")
    }

    @Test func activatingRunsActionAndRemoves() {
        let centre = make()
        var opened: [String] = []
        centre.post(note("a") { opened.append("a") })
        centre.post(note("music", isPersistent: true) { opened.append("music") })
        centre.expand()

        centre.notifications.forEach(centre.activate)
        #expect(opened == ["a", "music"])
        #expect(centre.notifications.map(\.id) == ["music"])
        #expect(centre.presentation == .collapsed)
    }

    @Test func actionsDismissUnlessPersistent() {
        let centre = make()
        var performed = 0
        let action = WebbNotification.Action("Go", icon: Image(systemName: "play")) { performed += 1 }
        centre.post(note("a"))
        centre.post(note("music", isPersistent: true))
        centre.expand()

        centre.notifications.forEach { centre.perform(action, on: $0) }
        #expect(performed == 2)
        #expect(centre.notifications.map(\.id) == ["music"])
        #expect(centre.presentation == .expanded)
    }

    @Test func updateKeepsPositionAndStaysQuiet() {
        let centre = make()
        centre.post(note("a", "old"))
        centre.post(note("b"))
        let banner = centre.banner?.id
        centre.update(id: "a") { $0.message = "new" }
        #expect(centre.notifications.map(\.message) == ["new", ""])
        #expect(centre.banner?.id == banner)
    }

    @Test func dismissAllKeepsPersistent() {
        let centre = make()
        centre.post(note("a"))
        centre.post(note("music", isPersistent: true))
        centre.post(note("b"))
        centre.dismissAll()
        #expect(centre.notifications.map(\.id) == ["music"])
    }

    @Test func groupsShareARowWithTheirTotalCount() throws {
        let centre = make()
        centre.post(note("a1", group: "a"))
        centre.post(note("b"))
        centre.post(note("a2", count: 3, group: "a"))
        #expect(rowIDs(centre) == ["b", "a2"])
        let group = try #require(rows(centre).last)
        #expect(group.count == 4)
        #expect(group.isFolded)
        #expect(group.hiddenCount == 1)

        centre.select(group)
        #expect(rowIDs(centre) == ["b", "a1", "a2"])
        #expect(rows(centre).allSatisfy { !$0.isFolded })
        #expect(rows(centre).map(\.canFold) == [false, false, true])
        #expect(rows(centre).last?.id == group.id)
    }

    @Test func aGroupIDDoesNotClashWithANotificationID() {
        let centre = make()
        centre.post(note("a"))
        centre.post(note("b", group: "a"))
        #expect(rowIDs(centre) == ["a", "b"])
    }

    @Test func aGrowingGroupKeepsShowingTheTappedNotification() {
        let centre = make()
        centre.post(note("a1", group: "a"))
        centre.expand()
        centre.post(note("a2", group: "a"))
        #expect(rowIDs(centre) == ["a1"])
        #expect(rows(centre).first?.count == 2)

        centre.dismiss(id: "a1")
        centre.post(note("b"))
        #expect(rowIDs(centre) == ["b", "a2"])
    }

    @Test func dismissingAFoldedGroupKeepsPersistentNotifications() throws {
        let centre = make()
        centre.post(note("a1", group: "a", isPersistent: true))
        centre.post(note("a2", group: "a"))
        centre.post(note("a3", group: "a"))
        centre.dismiss(try #require(rows(centre).first))
        #expect(rowIDs(centre) == ["a1"])

        centre.dismiss(groupID: "a")
        #expect(centre.presentation == .empty)
    }

    @Test func dismissingAnUnfoldedRowLeavesTheRestOfItsGroup() throws {
        let centre = make()
        centre.post(note("a1", group: "a"))
        centre.post(note("a2", group: "a"))
        centre.expand()
        centre.select(try #require(rows(centre).first))
        centre.dismiss(try #require(rows(centre).last))
        #expect(centre.notifications.count == 1)
    }

    @Test func onlyFoldedGroupsAreStacked() throws {
        let centre = make()
        centre.post(note("b", count: 5))
        for index in 1...4 { centre.post(note("a\(index)", group: "a")) }
        #expect(rows(centre).map(\.stackDepth) == [0, WebbMetrics.maximumStackDepth])
        centre.select(try #require(rows(centre).last))
        #expect(rows(centre).map(\.stackDepth) == [0, 0, 0, 0, 0])
    }

    @Test func aRegisteredCountReplacesTheTotal() {
        let centre = make()
        let mailbox = Mailbox()
        centre.registerCount(forGroup: "mail") { mailbox.unread }
        centre.post(note("inbox", count: 2, group: "mail"))
        centre.post(note("b", count: 2))
        #expect(rows(centre).map(\.count) == [7, 2])
        #expect(centre.groups.map(\.count) == [7, 2])
        #expect(rows(centre).first?.isFolded == false)

        mailbox.unread = 0
        centre.post(note("sent", group: "mail"))
        #expect(centre.groups.last?.count == 0)

        centre.unregisterCount(forGroup: "mail")
        #expect(centre.groups.last?.count == 3)
    }

    @Test func tappingAStackUnfoldsItBeforeOpeningAnything() throws {
        let centre = make()
        var opened: [String] = []
        centre.post(note("a1", group: "a") { opened.append("a1") })
        centre.post(note("a2", group: "a") { opened.append("a2") })
        centre.expand()

        centre.select(try #require(rows(centre).last))
        #expect(opened.isEmpty)
        #expect(centre.presentation == .expanded)

        centre.select(try #require(rows(centre).last))
        #expect(opened == ["a1"])
        #expect(centre.presentation == .collapsed)
    }

    @Test func rowsKeepTheirIdentityWhileFoldingAndDismissing() throws {
        let centre = make()
        centre.post(note("b"))
        for index in 1...3 { centre.post(note("a\(index)", group: "a")) }
        #expect(centre.items.map(\.id) == ["b", "a1", "a2", "a3"])
        #expect(centre.items.map(\.depth) == [0, 2, 1, 0])

        centre.select(try #require(centre.items.last))
        #expect(centre.items.map(\.id) == ["b", "a1", "a2", "a3"])
        #expect(centre.items.map(\.depth) == [0, 0, 0, 0])

        centre.fold(try #require(centre.items.last))
        #expect(centre.items.map(\.depth) == [0, 2, 1, 0])

        centre.dismiss(id: "a3")
        #expect(centre.items.map(\.id) == ["b", "a1", "a2"])
        #expect(centre.items.map(\.depth) == [0, 1, 0])
    }

    @Test func onlyUnfoldedGroupsAreSetApart() throws {
        let centre = make()
        centre.post(note("b"))
        centre.post(note("c"))
        for index in 1...2 { centre.post(note("a\(index)", group: "a")) }
        centre.post(note("d"))
        // b, c, a1 behind a2, d
        #expect(centre.items.allSatisfy { !$0.hasGapAbove })

        centre.select(try #require(centre.items.first { $0.isFolded }))
        #expect(centre.items.map(\.hasGapAbove) == [false, false, true, false, true])
    }

    @Test func dismissingATagReachesEverythingThatHasIt() {
        let centre = make()
        centre.post(note("a", tags: ["x", "y"]))
        centre.post(note("b", tags: ["y"]))
        centre.post(note("c", tags: ["x"], isPersistent: true))
        centre.post(note("d"))
        centre.dismiss(tag: "x")
        #expect(centre.notifications.map(\.id) == ["b", "d"])
        #expect(centre.banner?.notification.id == "b")
    }

    @Test func suppressedNotificationsComeBackInPlaceWithoutABanner() {
        let centre = make()
        centre.post(note("call", tags: ["x"], isPersistent: true))
        centre.post(note("b"))
        centre.suppress(tag: "x")
        #expect(centre.notifications.map(\.id) == ["b"])
        #expect(centre.banner?.notification.id == "b")

        centre.post(note("c", tags: ["x"]))
        #expect(centre.notifications.map(\.id) == ["b"])
        #expect(centre.allNotifications.map(\.id) == ["call", "b", "c"])

        centre.unsuppress(tag: "x")
        #expect(centre.notifications.map(\.id) == ["call", "b", "c"])
        centre.dismiss(id: "b")
        #expect(centre.banner == nil)
    }

    @Test func suppressingEverythingEmptiesTheBar() {
        let centre = make()
        centre.post(note("a", tags: ["x"]))
        centre.expand()
        centre.suppress(tag: "x")
        #expect(centre.presentation == .empty)
        centre.unsuppress(tag: "x")
        #expect(centre.presentation == .collapsed)
    }

    @Test func suppressedNotificationsCanBeUpdatedAndDismissed() {
        let centre = make()
        centre.suppress(tag: "x")
        centre.post(note("a", "old", tags: ["x"]))
        centre.post(note("b", tags: ["x"]))
        centre.update(id: "a") { $0.message = "new" }
        centre.dismiss(id: "b")
        centre.unsuppress(tag: "x")
        #expect(centre.notifications.map(\.message) == ["new"])
    }

    @Test func suppressingTheBottomRowPinsTheNextOne() {
        let centre = make()
        centre.post(note("a", tags: ["x"]))
        centre.post(note("b"))
        centre.expand()
        #expect(rowIDs(centre) == ["b", "a"])
        centre.suppress(tag: "x")
        centre.post(note("c"))
        #expect(rowIDs(centre) == ["c", "b"])
    }

    @Test func aTagStaysSuppressedUntilEveryViewIsGone() {
        let centre = make()
        let first = UUID(), second = UUID()
        centre.post(note("a", tags: ["x"]))
        centre.setSuppressedTags(["x"], forView: first)
        centre.setSuppressedTags(["x"], forView: second)
        centre.setSuppressedTags([], forView: first)
        centre.unsuppress(tag: "x")
        #expect(centre.presentation == .empty)
        centre.setSuppressedTags(["y"], forView: second)
        #expect(centre.presentation == .collapsed)
    }
}
