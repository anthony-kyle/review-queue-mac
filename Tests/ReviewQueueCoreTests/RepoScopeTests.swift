import Foundation
import Testing
@testable import ReviewQueueCore

@Suite struct RepoScopeTests {
    private let teamRepos = ["acme/web", "acme/api", "acme/legacy"]

    private func settings(added: [String] = [], removed: [String] = []) -> QueueSettings {
        var settings = QueueSettings()
        settings.teams = ["acme/web-team"]
        settings.addedRepos = added
        settings.removedRepos = removed
        return settings
    }

    @Test func effectiveReposAreTeamReposMinusRemovedThenAddedOnceEach() {
        let scope = settings(added: ["acme/tools", "ACME/Web"], removed: ["Acme/Legacy"]).effectiveRepos(teamRepos: teamRepos + ["acme/web"])
        #expect(scope == [
            ScopedRepo(name: "acme/web", source: .team),
            ScopedRepo(name: "acme/api", source: .team),
            ScopedRepo(name: "acme/tools", source: .added),
        ])
    }

    @Test func newTeamReposFlowInWhileRemovalsStick() {
        let chosen = settings(removed: ["acme/legacy"])
        let names = chosen.effectiveRepos(teamRepos: teamRepos + ["acme/new"]).map(\.name)
        #expect(names == ["acme/web", "acme/api", "acme/new"])
    }

    @Test func removingATeamRepoHidesItAndRestoringBringsItBack() {
        var chosen = settings()
        chosen.removeRepo("ACME/api", teamRepos: teamRepos)
        #expect(chosen.removedRepos == ["acme/api"])
        #expect(chosen.hiddenRepos(teamRepos: teamRepos) == ["acme/api"])
        #expect(!chosen.effectiveRepos(teamRepos: teamRepos).map(\.name).contains("acme/api"))
        chosen.restoreRepo("acme/API")
        #expect(chosen.removedRepos.isEmpty)
        #expect(chosen.effectiveRepos(teamRepos: teamRepos).map(\.name) == teamRepos)
    }

    @Test func removingAnAddedRepoDropsItWithoutHidingIt() {
        var chosen = settings(added: ["acme/tools"])
        chosen.removeRepo("Acme/Tools", teamRepos: teamRepos)
        #expect(chosen.addedRepos.isEmpty)
        #expect(chosen.removedRepos.isEmpty)
    }

    @Test func addingARemovedTeamRepoOnlyUnremovesIt() {
        var chosen = settings(removed: ["acme/legacy"])
        chosen.addRepos(["ACME/legacy", "acme/tools", "acme/tools", "not-a-repo"], teamRepos: teamRepos)
        #expect(chosen.removedRepos.isEmpty)
        #expect(chosen.addedRepos == ["acme/tools"])
        #expect(chosen.effectiveRepos(teamRepos: teamRepos).map(\.source) == [.team, .team, .team, .added])
    }

    @Test func removalsOfReposNoLongerOnATeamAreKeptButNotListed() {
        let chosen = settings(removed: ["acme/gone"])
        #expect(chosen.hiddenRepos(teamRepos: teamRepos).isEmpty)
        #expect(chosen.effectiveRepos(teamRepos: teamRepos + ["acme/gone"]).map(\.name) == teamRepos)
    }

    @Test func scopeNeedsATeamOrAnAddedRepo() {
        #expect(!QueueSettings().hasRepoScope)
        var addedOnly = QueueSettings()
        addedOnly.addRepos(["acme/tools"], teamRepos: [])
        #expect(addedOnly.hasRepoScope)
        #expect(addedOnly.effectiveRepos(teamRepos: []) == [ScopedRepo(name: "acme/tools", source: .added)])
    }

    @Test func pickerGroupsByOwnerLeavingOutListedReposAndFilteringBySearch() {
        let available = ["zeta/app", "acme/web", "acme/Billing", "acme/api", "acme-labs/search"]
        let groups = repoGroups(available, excluding: ["ACME/web"], search: "")
        #expect(groups.map(\.owner) == ["acme", "acme-labs", "zeta"])
        #expect(groups.first?.repos == ["acme/api", "acme/Billing"])
        #expect(repoGroups(available, excluding: [], search: " BILL ").flatMap(\.repos) == ["acme/Billing"])
        #expect(repoGroups(available, excluding: [], search: "nothing").isEmpty)
    }
}
