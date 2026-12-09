import AppKit
import Testing
@testable import ReviewQueue

@MainActor @Suite struct MenuBarLabelTests {
    @Test func equalPillsShareOneImage() throws {
        let first = try #require(MenuBarLabel.queue(high: 2, needs: 5).image)
        let second = try #require(MenuBarLabel.queue(high: 2, needs: 5).image)
        let other = try #require(MenuBarLabel.queue(high: 2, needs: 6).image)
        #expect(first === second)
        #expect(first !== other)
    }

    @Test func imageCarriesOneAndTwoTimesRepsAtItsPointSize() throws {
        let image = try #require(MenuBarLabel.myPrs(needsYou: 3, ready: 0, waiting: 0, behind: 0).image)
        let reps = image.representations.compactMap { $0 as? NSBitmapImageRep }
        #expect(reps.count == 2)
        #expect(image.size.width > 0 && image.size.height > 0)
        #expect(reps.allSatisfy { $0.size == image.size })
        let scales = reps.map { (CGFloat($0.pixelsHigh) / image.size.height).rounded() }.sorted()
        #expect(scales == [1, 2])
    }

    @Test func onlyIdleIsTemplate() throws {
        let idle = try #require(MenuBarLabel(pill: MenuBarPill(icon: "checklist", text: nil, tone: .idle), fallback: "").image)
        let urgent = try #require(MenuBarLabel.queue(high: 1, needs: 0).image)
        let clear = try #require(MenuBarLabel.queue(high: 0, needs: 0).image)
        #expect(idle.isTemplate)
        #expect(!urgent.isTemplate)
        #expect(!clear.isTemplate)
    }
}
