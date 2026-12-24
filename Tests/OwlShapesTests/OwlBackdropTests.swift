import OwlShapes
import SwiftUI
import Testing

struct OwlBackdropTests {
    private let rect = CGRect(x: 0, y: 0, width: 400, height: 100)

    @Test func reachesAroundTheCornersBelowIt() {
        let path = OwlBackdrop(edge: .top, cornerRadius: 50).path(in: rect)
        #expect(path.contains(CGPoint(x: 200, y: 99)))
        #expect(!path.contains(CGPoint(x: 200, y: 101)))
        #expect(path.contains(CGPoint(x: 1, y: 101)))
        #expect(path.contains(CGPoint(x: 399, y: 101)))
        #expect(!path.contains(CGPoint(x: 1, y: 151)))
    }

    @Test func reachesAroundTheCornersAboveIt() {
        let path = OwlBackdrop(edge: .bottom, cornerRadius: 50).path(in: rect)
        #expect(path.contains(CGPoint(x: 200, y: 1)))
        #expect(!path.contains(CGPoint(x: 200, y: -1)))
        #expect(path.contains(CGPoint(x: 1, y: -1)))
        #expect(!path.contains(CGPoint(x: 1, y: -51)))
    }

    @Test func isARectangleWithoutARadius() {
        #expect(OwlBackdrop(edge: .top, cornerRadius: 0).path(in: rect).boundingRect == rect)
    }
}
