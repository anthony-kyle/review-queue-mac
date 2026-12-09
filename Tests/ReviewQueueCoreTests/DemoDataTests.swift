import Foundation
import Testing
@testable import ReviewQueueCore

@Suite struct DemoDataTests {
    private let demo = DemoData(now: Date(timeIntervalSince1970: 1_800_000_000))

    @Test func queueShowcasesEveryBlockAndBothHiddenReasons() {
        let lists = blockLists(demo.prs, demo.settings)
        let high = lists[.high]?.shown ?? []
        #expect(high.count == 2)
        #expect(high.first.map { !$0.approvedByOthers.isEmpty && !$0.changesRequestedByOthers.isEmpty } == true)
        #expect(high.last?.sinceMyReviewUrl != nil)
        #expect(lists[.needs]?.shown.count == 3)
        #expect(lists[.needs]?.hidden.note == "2 approved by others, 1 with changes requested by others hidden")
        #expect(lists[.waiting]?.shown.count == 1)
        #expect(lists[.approved]?.shown.count == 1)
    }

    @Test func expandedHighPriorityCardShowsOnlyAMutedVercelFailure() {
        let card = demo.prs.dropFirst().first?.ignoringCi(demo.settings.ignoredCiSources)
        #expect(card?.ci == "SUCCESS")
        #expect(card?.failingChecks.isEmpty == true)
        #expect(card?.ignoredChecks.names == ["Vercel – acme-finance-lib"])
    }

    @Test func myPrsFillNeedsYouReadyWaitingBehindAndDrafts() {
        let context = MyPrsContext(me: DemoData.me, settings: demo.settings.myPrs, acknowledged: [])
        let lists = myBlockLists(withoutExcluded(demo.myPrs, demo.settings.myPrs), context)
        #expect(lists[.needsYou]?.shown.count == 2)
        #expect(lists[.ready]?.shown.map(\.isBehind) == [true])
        #expect(lists[.waiting]?.shown.count == 1)
        #expect(lists[.behind]?.shown.count == 1)
        #expect(lists[.drafts]?.shown.count == 1)
        #expect(demo.myPrs.count == 7)
        #expect(lists[.needsYou]?.shown.flatMap { newComments($0, context) }.map(\.author) == ["priya-n", "cursor"])
    }

    @Test func repoListShowsTeamAndAddedReposWithOneHidden() {
        let scope = demo.settings.effectiveRepos(teamRepos: demo.teamRepos)
        #expect(scope.filter { $0.source == .added }.map(\.name) == ["acme/acme-tools", "acme/acme-design-system"])
        #expect(scope.filter { $0.source == .team }.count == 3)
        #expect(demo.settings.hiddenRepos(teamRepos: demo.teamRepos) == ["acme/acme-legacy-billing"])
        #expect(Set(demo.prs.map { "\($0.owner)/\($0.repo)" }).isSubset(of: Set(scope.map(\.name))))
        #expect(!repoGroups(demo.myRepos, excluding: scope.map(\.name), search: "").isEmpty)
    }

    @Test func agesAreRelativeToNow() {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let ages = blockLists(demo.prs, demo.settings)[.high]?.shown.map { compactAge($0.createdAt, now: now) }
        #expect(ages == ["2d", "20h"])
    }
}
