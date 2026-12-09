import Foundation
import Testing
@testable import ReviewQueueCore

@Suite struct SettingsDecodingTests {
    private func settings(_ json: String) throws -> QueueSettings {
        try JSONDecoder().decode(QueueSettings.self, from: Data(json.utf8))
    }

    @Test func unknownStatsPanelKeepsEveryOtherSetting() throws {
        var saved = QueueSettings()
        saved.intervalMinutes = 5
        saved.teams = ["acme/team-eng"]
        saved.highUsers = ["pinned"]
        saved.hiddenDetails = [CardDetail.allCases[0]]
        saved.blockPrefs[.needs] = BlockPrefs(sort: .newest, isOthersApprovedShown: true, isOthersChangesRequestedShown: false, grouping: .author)
        saved.notifyHigh = false
        saved.myPrs.excludedOrgs = ["acme"]
        saved.myPrs.blockSorts[.waiting] = .newest
        saved.statsPanel = .leaderboard
        var object = try #require(JSONSerialization.jsonObject(with: JSONEncoder().encode(saved)) as? [String: Any])
        object["statsPanel"] = "values"
        object["journal"] = ["entries": []]

        let loaded = try JSONDecoder().decode(QueueSettings.self, from: JSONSerialization.data(withJSONObject: object))

        var expected = saved
        expected.statsPanel = QueueSettings().statsPanel
        #expect(loaded == expected)
    }

    @Test func unknownGroupingOrSortInBlockPrefsKeepsTheRest() throws {
        let loaded = try settings(#"""
        {"teams":["acme/team-eng"],"blockPrefs":{
            "needs":{"sort":"newest","isOthersApprovedShown":true,"isOthersChangesRequestedShown":false,"grouping":"reviewer"},
            "high":{"sort":"sideways","isOthersApprovedShown":false,"isOthersChangesRequestedShown":true,"grouping":"story"}
        }}
        """#)

        #expect(loaded.teams == ["acme/team-eng"])
        #expect(loaded.blockPrefs[.needs] == BlockPrefs(sort: .newest, isOthersApprovedShown: true, isOthersChangesRequestedShown: false, grouping: .age))
        #expect(loaded.blockPrefs[.high] == BlockPrefs(sort: .oldest, isOthersApprovedShown: false, isOthersChangesRequestedShown: true, grouping: .story))
    }

    @Test func unreadableBlockEntriesDropAloneAndTheOthersStay() throws {
        let loaded = try settings(#"""
        {"blockPrefs":{
            "needs":{"sort":"newest","isOthersApprovedShown":true},
            "someFutureBlock":{"sort":"newest","isOthersApprovedShown":true},
            "low":{"sort":"newest"}
        },"myPrs":{"blockSorts":{"waiting":"newest","someFutureBlock":"newest","ready":"sideways"}}}
        """#)

        #expect(loaded.blockPrefs == [.needs: BlockPrefs(sort: .newest, isOthersApprovedShown: true, isOthersChangesRequestedShown: true)])
        #expect(loaded.myPrs.blockSorts == [.waiting: .newest])
    }

    @Test func unknownHiddenDetailIsSkippedAndKnownOnesStay() throws {
        let known = CardDetail.allCases[0]
        let loaded = try settings(#"{"hiddenDetails":["someFutureDetail","\#(known.rawValue)"],"teams":["acme/team-eng"]}"#)

        #expect(loaded.hiddenDetails == [known])
        #expect(loaded.teams == ["acme/team-eng"])
    }

    @Test func settingsWithoutRepoOverlayLoadEmptyAndSavedOnesRoundTrip() throws {
        let old = try settings(#"{"teams":["acme/team-eng"],"repoAccess":"write"}"#)
        #expect(old.addedRepos.isEmpty)
        #expect(old.removedRepos.isEmpty)
        #expect(old.repoAccess == .write)

        var saved = old
        saved.addedRepos = ["acme/tools"]
        saved.removedRepos = ["acme/legacy"]
        #expect(try JSONDecoder().decode(QueueSettings.self, from: JSONEncoder().encode(saved)) == saved)

        let wrong = try settings(#"{"teams":["acme/team-eng"],"addedRepos":"acme/tools","removedRepos":["acme/legacy"]}"#)
        #expect(wrong.addedRepos.isEmpty)
        #expect(wrong.removedRepos == ["acme/legacy"])
        #expect(wrong.teams == ["acme/team-eng"])
    }

    @Test func wrongTypedFieldFallsBackAlone() throws {
        let loaded = try settings(#"{"intervalMinutes":"often","teams":["acme/team-eng"],"myPrs":{"notifyClosed":"no","notifyComments":false}}"#)

        #expect(loaded.intervalMinutes == QueueSettings().intervalMinutes)
        #expect(loaded.teams == ["acme/team-eng"])
        #expect(loaded.myPrs.notifyClosed == MyPrsSettings().notifyClosed)
        #expect(loaded.myPrs.notifyComments == false)
    }
}
