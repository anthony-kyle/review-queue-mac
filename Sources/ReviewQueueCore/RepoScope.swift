import Foundation

/// One `owner/name` repo the review queue and statistics cover, and whether it came from a chosen team or was added by
/// hand.
public struct ScopedRepo: Hashable, Identifiable, Sendable {
    public enum Source: String, Sendable {
        case team, added
    }

    public let name: String
    public let source: Source

    public var id: String { name.lowercased() }

    public init(name: String, source: Source) {
        self.name = name
        self.source = source
    }
}

/// The repos an "Add repos" sheet offers from one owner.
public struct RepoGroup: Hashable, Identifiable, Sendable {
    public let owner: String
    public let repos: [String]

    public var id: String { owner }
}

extension QueueSettings {
    /// Whether the queue can cover any repo at all: a team chosen or a repo added by hand.
    public var hasRepoScope: Bool {
        !teams.isEmpty || !addedRepos.isEmpty
    }

    /// The chosen teams' repos minus the ones removed by hand, then the added ones, each once regardless of case.
    public func effectiveRepos(teamRepos: [String]) -> [ScopedRepo] {
        let kept = unique(teamRepos).filter { !containsName(removedRepos, $0) }.map { ScopedRepo(name: $0, source: .team) }
        let added = addedRepos.filter { !containsName(kept.map(\.name), $0) }.map { ScopedRepo(name: $0, source: .added) }
        return kept + added
    }

    /// Removed team repos that are still team repos, so a removal of a repo the teams no longer hold is kept but not
    /// listed; it applies again if the repo returns to a team.
    public func hiddenRepos(teamRepos: [String]) -> [String] {
        teamRepos.filter { containsName(removedRepos, $0) }
    }

    /// Puts each `owner/name` repo back in scope: a removed team repo is restored, anything else is added. A value without
    /// a slash is skipped.
    public mutating func addRepos(_ repos: [String], teamRepos: [String]) {
        for repo in repos where repo.contains("/") {
            removedRepos = toggledNameIgnoringCase(removedRepos, repo, isOn: false)
            if !containsName(teamRepos, repo) { addedRepos = toggledNameIgnoringCase(addedRepos, repo, isOn: true) }
        }
    }

    /// Takes a repo out of scope: an added repo is dropped, and a team repo is remembered as removed so new team repos
    /// still flow in while this one stays out.
    public mutating func removeRepo(_ repo: String, teamRepos: [String]) {
        addedRepos = toggledNameIgnoringCase(addedRepos, repo, isOn: false)
        if let teamRepo = matchingName(teamRepos, repo) { removedRepos = toggledNameIgnoringCase(removedRepos, teamRepo, isOn: true) }
    }

    /// Brings a removed team repo back into scope.
    public mutating func restoreRepo(_ repo: String) {
        removedRepos = toggledNameIgnoringCase(removedRepos, repo, isOn: false)
    }
}

/// `available` minus anything in `excluded`, narrowed to names containing `search` (ignoring case and surrounding
/// spaces), grouped by owner, owners and repos sorted without case.
public func repoGroups(_ available: [String], excluding excluded: [String], search: String) -> [RepoGroup] {
    let term = search.trimmingCharacters(in: .whitespacesAndNewlines)
    let shown = available.filter { !containsName(excluded, $0) && (term.isEmpty || $0.localizedCaseInsensitiveContains(term)) }
    let byOwner = Dictionary(grouping: shown) { String($0.split(separator: "/", maxSplits: 1).first ?? "") }
    return byOwner.keys.sorted(by: isOrderedIgnoringCase).map { owner in
        RepoGroup(owner: owner, repos: (byOwner[owner] ?? []).sorted(by: isOrderedIgnoringCase))
    }
}

private func isOrderedIgnoringCase(_ a: String, _ b: String) -> Bool {
    a.caseInsensitiveCompare(b) == .orderedAscending
}
