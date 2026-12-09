import Foundation
import os

/// Everything the person chooses in Settings. Decoding fills defaults for any field an older version never wrote.
public struct QueueSettings: Codable, Equatable, Sendable {
    public static let intervals = [5, 10, 15, 30, 60]

    public var intervalMinutes = 15
    public var teams: [String] = []
    public var repoAccess: RepoAccess = .owned
    public var addedRepos: [String] = []
    public var removedRepos: [String] = []
    public var highUsers: [String] = []
    public var lowUsers: [String] = []
    public var hiddenDetails: [CardDetail] = []
    public var blockPrefs: [Block: BlockPrefs] = [:]
    public var linearWorkspace = ""
    public var ignoredCiSources: [String] = []
    public var allowedBotAuthors: [String] = []
    public var notifyHigh = true
    public var repeatHighReminders = true
    public var notifyNeeds = true
    public var notifyReviewRequested = true
    public var highSound = "Sosumi"
    public var normalSound = "Glass"
    public var myPrs = MyPrsSettings()
    public var statsPanel = StatsPanel.trend
    public var sprintTeam: LinearTeam?

    public init() {}

    enum CodingKeys: String, CodingKey {
        case intervalMinutes, teams, repoAccess, addedRepos, removedRepos, highUsers, lowUsers, hiddenDetails, blockPrefs, linearWorkspace, ignoredCiSources, allowedBotAuthors
        case notifyHigh, repeatHighReminders, notifyNeeds, notifyReviewRequested, highSound, normalSound, myPrs
        case statsPanel, sprintTeam
    }

    private enum LegacyKeys: String, CodingKey {
        case isLeaderboardShown
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = QueueSettings()
        intervalMinutes = c.value(.intervalMinutes, or: d.intervalMinutes)
        teams = c.value(.teams, or: d.teams)
        repoAccess = c.value(.repoAccess, or: d.repoAccess)
        addedRepos = c.value(.addedRepos, or: d.addedRepos)
        removedRepos = c.value(.removedRepos, or: d.removedRepos)
        highUsers = c.value(.highUsers, or: d.highUsers)
        lowUsers = c.value(.lowUsers, or: d.lowUsers)
        hiddenDetails = c.elements(.hiddenDetails, or: d.hiddenDetails)
        blockPrefs = c.entries(.blockPrefs, or: d.blockPrefs)
        linearWorkspace = c.value(.linearWorkspace, or: d.linearWorkspace)
        ignoredCiSources = c.value(.ignoredCiSources, or: d.ignoredCiSources)
        allowedBotAuthors = c.value(.allowedBotAuthors, or: d.allowedBotAuthors)
        notifyHigh = c.value(.notifyHigh, or: d.notifyHigh)
        repeatHighReminders = c.value(.repeatHighReminders, or: d.repeatHighReminders)
        notifyNeeds = c.value(.notifyNeeds, or: d.notifyNeeds)
        notifyReviewRequested = c.value(.notifyReviewRequested, or: d.notifyReviewRequested)
        highSound = c.value(.highSound, or: d.highSound)
        normalSound = c.value(.normalSound, or: d.normalSound)
        myPrs = c.value(.myPrs, or: d.myPrs)
        let wasLeaderboardShown = try decoder.container(keyedBy: LegacyKeys.self).value(.isLeaderboardShown, or: false)
        statsPanel = c.value(.statsPanel, or: wasLeaderboardShown ? .leaderboard : d.statsPanel)
        sprintTeam = c.value(.sprintTeam, or: d.sprintTeam)
    }

    public func people(_ list: PeopleList) -> [String] {
        switch list {
        case .highUsers: highUsers
        case .lowUsers: lowUsers
        }
    }

    public mutating func setPerson(_ login: String, in list: PeopleList, isOn: Bool) {
        switch list {
        case .highUsers: highUsers = toggled(highUsers, login, isOn: isOn)
        case .lowUsers: lowUsers = toggled(lowUsers, login, isOn: isOn)
        }
    }

    /// Pins or unpins an author to High priority; pinning also unmutes them.
    public mutating func togglePin(_ author: String) {
        let isPinned = highUsers.contains(author)
        setPerson(author, in: .highUsers, isOn: !isPinned)
        setPerson(author, in: .lowUsers, isOn: false)
    }

    /// Mutes or unmutes an author into Low priority; muting also unpins them.
    public mutating func toggleMute(_ author: String) {
        let isMuted = lowUsers.contains(author)
        setPerson(author, in: .lowUsers, isOn: !isMuted)
        setPerson(author, in: .highUsers, isOn: false)
    }

    public mutating func setTeam(_ team: String, isOn: Bool) {
        teams = toggled(teams, team, isOn: isOn)
    }

    public mutating func setDetail(_ detail: CardDetail, isShown: Bool) {
        hiddenDetails = toggled(hiddenDetails, detail, isOn: !isShown)
    }

    /// Adds (trimmed, ignoring blanks) or removes a CI source whose failing checks stop counting; sources match without case.
    public mutating func setIgnoredCiSource(_ source: String, isOn: Bool) {
        ignoredCiSources = toggledNameIgnoringCase(ignoredCiSources, source, isOn: isOn)
    }

    /// Adds (trimmed, ignoring blanks) or removes a bot whose PRs the review queue keeps; bots match without case or a `[bot]` suffix.
    public mutating func setAllowedBotAuthor(_ login: String, isOn: Bool) {
        let match = allowedBotAuthors.first { botKey($0) == botKey(login) }
        allowedBotAuthors = toggledName(allowedBotAuthors, match ?? login, isOn: isOn)
    }

    public func shows(_ detail: CardDetail) -> Bool {
        !hiddenDetails.contains(detail)
    }
}

/// What the statistics window shows below the metric cards. Settings saved before the switch carried a leaderboard
/// toggle, which decodes as `leaderboard` when it was on.
public enum StatsPanel: String, Codable, CaseIterable, Identifiable, Sendable {
    case trend, leaderboard

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .trend: "Trend"
        case .leaderboard: "Leaderboard"
        }
    }
}

/// The My PRs menu's own choices: what to leave out, whose comments count, which events notify, and block order.
public struct MyPrsSettings: Codable, Equatable, Sendable {
    public var excludedOrgs: [String] = []
    public var excludedRepos: [String] = []
    public var isBotCommentsShown = true
    public var ignoredCommenters: [String] = []
    public var notifyComments = true
    public var notifyApproved = true
    public var notifyChangesRequested = true
    public var notifyCiFailing = true
    public var notifyConflict = true
    public var notifyClosed = true
    public var blockSorts: [MyBlock: BlockSort] = [:]

    public init() {}

    enum CodingKeys: String, CodingKey {
        case excludedOrgs, excludedRepos, isBotCommentsShown, ignoredCommenters
        case notifyComments, notifyApproved, notifyChangesRequested, notifyCiFailing, notifyConflict, notifyClosed, blockSorts
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = MyPrsSettings()
        excludedOrgs = c.value(.excludedOrgs, or: d.excludedOrgs)
        excludedRepos = c.value(.excludedRepos, or: d.excludedRepos)
        isBotCommentsShown = c.value(.isBotCommentsShown, or: d.isBotCommentsShown)
        ignoredCommenters = c.value(.ignoredCommenters, or: d.ignoredCommenters)
        notifyComments = c.value(.notifyComments, or: d.notifyComments)
        notifyApproved = c.value(.notifyApproved, or: d.notifyApproved)
        notifyChangesRequested = c.value(.notifyChangesRequested, or: d.notifyChangesRequested)
        notifyCiFailing = c.value(.notifyCiFailing, or: d.notifyCiFailing)
        notifyConflict = c.value(.notifyConflict, or: d.notifyConflict)
        notifyClosed = c.value(.notifyClosed, or: d.notifyClosed)
        blockSorts = c.entries(.blockSorts, or: d.blockSorts)
    }

    public func sort(_ block: MyBlock) -> BlockSort {
        blockSorts[block] ?? .oldest
    }

    /// Adds (trimmed, ignoring blanks) or removes an org whose PRs My PRs leaves out.
    public mutating func setExcludedOrg(_ org: String, isOn: Bool) {
        excludedOrgs = toggledName(excludedOrgs, org, isOn: isOn)
    }

    /// Adds or removes an `owner/name` repo whose PRs My PRs leaves out; a value without a slash is not added.
    public mutating func setExcludedRepo(_ repo: String, isOn: Bool) {
        guard !isOn || repo.contains("/") else { return }
        excludedRepos = toggledName(excludedRepos, repo, isOn: isOn)
    }

    public mutating func setIgnored(_ login: String, isOn: Bool) {
        ignoredCommenters = toggledName(ignoredCommenters, login, isOn: isOn)
    }

}

/// `toggled` for a typed-in name: trimmed, and unchanged when blank.
func toggledName(_ list: [String], _ name: String, isOn: Bool) -> [String] {
    let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty else { return list }
    return toggled(list, trimmed, isOn: isOn)
}

/// `toggledName` matching without case: removing drops the stored spelling, and adding keeps an existing one.
func toggledNameIgnoringCase(_ list: [String], _ name: String, isOn: Bool) -> [String] {
    let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
    return toggledName(list, matchingName(list, trimmed) ?? trimmed, isOn: isOn)
}

/// The spelling `list` stores for `name`, compared without case.
func matchingName(_ list: [String], _ name: String) -> String? {
    list.first { $0.caseInsensitiveCompare(name) == .orderedSame }
}

/// Whether `list` holds `name`, compared without case.
func containsName(_ list: [String], _ name: String) -> Bool {
    matchingName(list, name) != nil
}

/// Adds `item` at the end when absent (`isOn`) or removes it, keeping the existing order.
func toggled<T: Equatable>(_ list: [T], _ item: T, isOn: Bool) -> [T] {
    if isOn { return list.contains(item) ? list : list + [item] }
    return list.filter { $0 != item }
}

/// Notes settings fields that were present but unreadable, so a reset to a default can be traced to its key.
private let settingsLog = Logger(subsystem: AppIdentity.bundleId, category: "settings")

extension KeyedDecodingContainer {
    /// The field at `key`, or `fallback` when it is absent, null or fails to decode, so one value written by another
    /// build (an enum case this build lacks) resets only that field instead of failing the whole settings file.
    func value<T: Decodable>(_ key: Key, or fallback: T) -> T {
        readable(T.self, at: key) ?? fallback
    }

    /// An enum-keyed map at `key` that keeps every entry it can read: an entry whose key this build does not know, or
    /// whose value fails to decode, is dropped; `fallback` only when the field is absent or not an object.
    func entries<E: RawRepresentable<String> & Hashable, V: Decodable>(_ key: Key, or fallback: [E: V]) -> [E: V] {
        guard let raw = readable([String: Lenient<V>].self, at: key) else { return fallback }
        let kept = raw.compactMap { name, entry in E(rawValue: name).flatMap { key in entry.value.map { (key, $0) } } }
        let dropped = Set(raw.keys).subtracting(kept.map(\.0.rawValue)).sorted()
        if !dropped.isEmpty {
            settingsLog.error("Dropped unreadable entries \(dropped, privacy: .public) of \(key.stringValue, privacy: .public)")
        }
        return Dictionary(uniqueKeysWithValues: kept)
    }

    /// A list at `key` that keeps every element it can read, skipping one this build does not know; `fallback` only
    /// when the field is absent or not an array.
    func elements<E: Decodable>(_ key: Key, or fallback: [E]) -> [E] {
        guard let raw = readable([Lenient<E>].self, at: key) else { return fallback }
        let kept = raw.compactMap(\.value)
        if kept.count < raw.count {
            settingsLog.error("Dropped \(raw.count - kept.count) unreadable elements of \(key.stringValue, privacy: .public)")
        }
        return kept
    }

    /// The field at `key`, nil when absent or null; a present field that fails to decode is logged and read as nil.
    private func readable<T: Decodable>(_ type: T.Type, at key: Key) -> T? {
        do {
            return try decodeIfPresent(type, forKey: key)
        } catch {
            settingsLog.error("Reset unreadable setting \(key.stringValue, privacy: .public): \(error)")
            return nil
        }
    }
}

/// A value that decodes to nil instead of throwing, so one bad entry cannot fail the collection around it.
private struct Lenient<V: Decodable>: Decodable {
    let value: V?

    init(from decoder: any Decoder) throws {
        value = try? V(from: decoder)
    }
}
