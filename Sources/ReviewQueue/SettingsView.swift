import ReviewQueueCore
import SwiftUI

/// The settings window in three tabs: the review queue's own choices, My PRs, and General for what both menus share
/// (Linear, refresh, card details, sound, launch at login). Each menu's Settings button opens its own tab. The window
/// is 700 points tall unless `maxHeight` lifts the cap, which screenshot mode does so a whole tab fits.
struct SettingsView: View {
    @Bindable var model: AppModel
    var maxHeight: CGFloat = 700

    var body: some View {
        TabView(selection: $model.settingsTab) {
            ReviewQueueSettings(model: model)
                .tabItem { Label("Review queue", systemImage: "tray.full") }
                .tag(SettingsTab.reviewQueue)
            MyPrsSettingsView(model: model)
                .tabItem { Label("My PRs", systemImage: "person.crop.circle") }
                .tag(SettingsTab.myPrs)
            GeneralSettings(model: model)
                .tabItem { Label("General", systemImage: "gearshape") }
                .tag(SettingsTab.general)
        }
        .frame(width: 540)
        .frame(minHeight: 700, maxHeight: maxHeight)
        .onAppear { model.loadTeamsIfNeeded() }
    }
}

/// Teams, repo access, the repo list, per-block prefs and the review queue's notification rules.
private struct ReviewQueueSettings: View {
    @Bindable var model: AppModel
    @State private var isAddingRepos = false

    var body: some View {
        Form {
            teams
            allowedBotAuthors
            ForEach(Block.allCases) { block in
                BlockSettings(model: model, block: block)
            }
            Section("Notifications") {
                Toggle("High priority alerts", isOn: settingsBinding(model, \.notifyHigh))
                Toggle("Repeat High priority reminders every refresh", isOn: settingsBinding(model, \.repeatHighReminders))
                    .disabled(!model.settings.notifyHigh)
                Toggle("New in Needs review", isOn: settingsBinding(model, \.notifyNeeds))
                Toggle("Review requested from you", isOn: settingsBinding(model, \.notifyReviewRequested))
            }
        }
        .formStyle(.grouped)
    }

    private var allowedBotAuthors: some View {
        Section {
            LoginList(
                logins: model.settings.allowedBotAuthors,
                emptyText: "No allowed bot authors.",
                onRemove: { login in model.update(refreshAfter: true) { $0.setAllowedBotAuthor(login, isOn: false) } },
                add: LoginList.Add(title: "Bot login", prompt: "e.g. release-bot") { login in
                    model.update(refreshAfter: true) { $0.setAllowedBotAuthor(login, isOn: true) }
                }
            )
        } header: {
            Text("Allowed bot authors")
        } footer: {
            Text("PRs opened by bots are hidden from the queue unless the bot is listed here. Enter the login with or without [bot].")
        }
    }

    private var teams: some View {
        Section {
            if model.settings.teams.isEmpty {
                Text("No team chosen yet.").foregroundStyle(.secondary)
            }
            ForEach(model.settings.teams, id: \.self) { team in
                RemovableRow(name: team) { model.update(refreshAfter: true) { $0.setTeam(team, isOn: false) } }
            }
            AddPicker(title: "Add team", options: model.availableTeams.filter { !model.settings.teams.contains($0) }) { team in
                model.update(refreshAfter: true) { $0.setTeam(team, isOn: true) }
            }
            Picker("Which team repos", selection: settingsBinding(model, \.repoAccess, refreshAfter: true)) {
                ForEach(RepoAccess.allCases) { Text($0.label).tag($0) }
            }
            repos
        } header: {
            Text("Teams and repos")
        } footer: {
            Text("Open PRs in these repos make up the queue and review statistics. Team repos follow the teams and access above, so new ones join by themselves; a removed team repo stays hidden until restored.")
        }
        .task(id: [model.settings.repoAccess.rawValue] + model.settings.teams) { model.loadTeamReposIfNeeded() }
        .sheet(isPresented: $isAddingRepos) { AddReposSheet(model: model) }
    }

    @ViewBuilder
    private var repos: some View {
        let effective = model.effectiveRepos
        let hidden = model.hiddenRepos
        DisclosureGroup("Repositories (\(effective.count))", isExpanded: $model.isRepoListShown) {
            if model.isLoadingTeamRepos {
                Text("Loading team repos…").foregroundStyle(.secondary).font(.callout)
            } else if let error = model.teamReposError {
                HStack(alignment: .firstTextBaseline) {
                    Text("Couldn't list team repos: \(error)").foregroundStyle(.red).font(.callout)
                    Spacer()
                    Button("Retry") { model.loadTeamReposIfNeeded() }
                }
            }
            if effective.isEmpty {
                Text("No repos yet.").foregroundStyle(.secondary)
            }
            ForEach(effective) { repo in
                RemovableRow(name: repo.name, tag: repo.source.rawValue) { model.removeRepo(repo.name) }
            }
        }
        if !hidden.isEmpty {
            DisclosureGroup("Hidden (\(hidden.count))", isExpanded: $model.isHiddenRepoListShown) {
                ForEach(hidden, id: \.self) { repo in
                    RemovableRow(name: repo, action: "Restore") { model.restoreRepo(repo) }
                }
            }
        }
        Button("Add repos…") { isAddingRepos = true }
    }
}

/// Linear sign-in and workspace, the shared refresh interval, card details, the loud sound and launch at login.
private struct GeneralSettings: View {
    let model: AppModel

    var body: some View {
        Form {
            linear
            Section("Refresh") {
                Picker("Refresh every", selection: settingsBinding(model, \.intervalMinutes)) {
                    ForEach(QueueSettings.intervals, id: \.self) { Text("\($0) minutes").tag($0) }
                }
            }
            cardDetails
            ignoredCiSources
            Section {
                HStack {
                    Picker("Loud alert sound", selection: settingsBinding(model, \.highSound)) {
                        ForEach(AlertSound.available, id: \.self) { Text($0).tag($0) }
                    }
                    Button("Test") { model.testSound() }
                }
                HStack {
                    Picker("Normal alert sound", selection: settingsBinding(model, \.normalSound)) {
                        ForEach(AlertSound.available, id: \.self) { Text($0).tag($0) }
                    }
                    Button("Test") { model.testNormalSound() }
                }
            } header: {
                Text("Sound")
            } footer: {
                Text("Loud plays three times for High priority alerts and changes requested on your PRs. Normal plays once for everything else.")
            }
            Section("Notifications") {
                LabeledContent("Permission", value: model.notificationPermission)
                HStack {
                    Button("Send test notification") { model.testNotification() }
                    Button("Open Notification Settings") { model.openNotificationSettings() }
                }
            }
            .onAppear { model.checkNotificationPermission() }
            Section("Startup") {
                Toggle("Launch at login", isOn: Binding(get: { model.isLaunchAtLogin }, set: { model.setLaunchAtLogin($0) }))
                if let error = model.launchAtLoginError {
                    Text(error).foregroundStyle(.red).font(.callout)
                }
            }
        }
        .formStyle(.grouped)
    }

    private var cardDetails: some View {
        Section {
            ForEach(CardDetail.allCases) { detail in
                Toggle(detail.label, isOn: Binding(
                    get: { model.settings.shows(detail) },
                    set: { isShown in model.update { $0.setDetail(detail, isShown: isShown) } }
                ))
            }
        } header: {
            Text("Card details")
        } footer: {
            Text("Choose which lines each card shows, in both menus. Pin / mute buttons only appear in the review queue.")
        }
    }

    private var ignoredCiSources: some View {
        Section {
            if model.settings.ignoredCiSources.isEmpty {
                Text("No ignored CI sources.").foregroundStyle(.secondary)
            }
            ForEach(model.settings.ignoredCiSources, id: \.self) { source in
                RemovableRow(name: source) { model.setCiSourceIgnored(source, isOn: false) }
            }
            AddField(title: "CI source", prompt: "e.g. vercel") { model.setCiSourceIgnored($0, isOn: true) }
        } header: {
            Text("Ignored CI sources")
        } footer: {
            Text("Failing checks from these workflows or CI apps stop counting as CI failing, in both menus. Click the speaker beside a failing check on a card to mute its source.")
        }
    }

    private var linear: some View {
        Section {
            HStack {
                Text(model.isLinearSignedIn ? "Signed in to Linear" : "Not signed in")
                    .foregroundStyle(model.isLinearSignedIn ? .primary : .secondary)
                Spacer()
                if model.isSigningInToLinear {
                    ProgressView().controlSize(.small)
                    Button("Cancel") { model.cancelLinearSignIn() }
                } else if model.isLinearSignedIn {
                    Button("Sign out") { model.signOutOfLinear() }
                } else {
                    Button("Sign in with Linear") { model.signInToLinear() }
                }
            }
            if let error = model.linearSignInError {
                Text(error).foregroundStyle(.red).font(.callout)
            }
            TextField("Workspace slug", text: settingsBinding(model, \.linearWorkspace), prompt: Text("e.g. acme"))
            if model.isLinearSignedIn {
                sprintTeam
            }
        } header: {
            Text("Linear")
        } footer: {
            Text("Signing in lets the app find each PR's Linear review through Linear's MCP server; sign-in finishes in your browser. The workspace slug links story ids when no review URL has revealed it; leave blank to show stories as plain text. The sprint team's cycles add a Sprint period to Review statistics.")
        }
    }

    /// The team whose cycles Sprint follows, from the workspace's teams; the chosen team stays listed while they load, and
/// a failed or empty load says so with Retry instead of leaving only None.
    private var sprintTeam: some View {
        let chosen = model.settings.sprintTeam
        let teams = unique(model.linearTeams + (chosen.map { [$0] } ?? []))
        return VStack(alignment: .leading, spacing: 4) {
            Picker("Sprint team", selection: Binding(
                get: { chosen?.id ?? "" },
                set: { id in model.setSprintTeam(teams.first { $0.id == id }) }
            )) {
                Text("None").tag("")
                ForEach(teams) { Text($0.label).tag($0.id) }
            }
            if model.isLoadingLinearTeams {
                Text("Loading Linear teams…").foregroundStyle(.secondary).font(.callout)
            } else if let error = model.linearTeamsError {
                HStack(alignment: .firstTextBaseline) {
                    Text("Couldn't list Linear teams: \(error)").foregroundStyle(.red).font(.callout)
                    Spacer()
                    Button("Retry") { model.loadLinearTeamsIfNeeded() }
                }
            } else if model.linearTeams.isEmpty {
                HStack(alignment: .firstTextBaseline) {
                    Text("No Linear teams listed yet.").foregroundStyle(.secondary).font(.callout)
                    Spacer()
                    Button("Retry") { model.loadLinearTeamsIfNeeded() }
                }
            }
        }
        .task(id: model.isLinearSignedIn) { model.loadLinearTeamsIfNeeded() }
    }
}

/// A block's sort order, approved-by-others and changes-requested-by-others inclusions and, for High and Low priority,
/// whose PRs always land there.
private struct BlockSettings: View {
    let model: AppModel
    let block: Block

    var body: some View {
        let prefs = blockPrefsOf(model.settings, block)
        Section(block.label) {
            Picker("Sort order", selection: Binding(get: { prefs.sort }, set: { sort in save { $0.sort = sort } })) {
                ForEach(BlockSort.allCases) { Text($0.label).tag($0) }
            }
            Toggle("Include PRs approved by others", isOn: Binding(
                get: { prefs.isOthersApprovedShown },
                set: { isShown in save { $0.isOthersApprovedShown = isShown } }
            ))
            Toggle("Include PRs with changes requested by others", isOn: Binding(
                get: { prefs.isOthersChangesRequestedShown },
                set: { isShown in save { $0.isOthersChangesRequestedShown = isShown } }
            ))
            if let list = block.peopleList {
                people(list)
            }
        }
    }

    @ViewBuilder
    private func people(_ list: PeopleList) -> some View {
        let chosen = model.settings.people(list)
        if chosen.isEmpty {
            Text("Nobody yet.").foregroundStyle(.secondary)
        }
        ForEach(chosen, id: \.self) { login in
            RemovableRow(name: login) { model.update { $0.setPerson(login, in: list, isOn: false) } }
        }
        let addable = model.people.filter { !model.settings.highUsers.contains($0) && !model.settings.lowUsers.contains($0) }
        AddPicker(title: "Add person", options: addable) { login in
            model.update { $0.setPerson(login, in: list, isOn: true) }
        }
    }

    private func save(_ change: @escaping (inout BlockPrefs) -> Void) {
        model.update { $0.updateBlockPrefs(block, change) }
    }
}

/// A two-way binding to one setting that saves through `AppModel.update`.
@MainActor
func settingsBinding<T>(_ model: AppModel, _ keyPath: WritableKeyPath<QueueSettings, T>, refreshAfter: Bool = false) -> Binding<T> {
    Binding(
        get: { model.settings[keyPath: keyPath] },
        set: { value in model.update(refreshAfter: refreshAfter) { $0[keyPath: keyPath] = value } }
    )
}

/// A list of logins with a Remove button each, an empty-state line, and an optional add field.
struct LoginList: View {
    /// The add field's title, placeholder and handler; omit it for a list that is only filled elsewhere.
    struct Add {
        let title: String
        let prompt: String
        let onAdd: (String) -> Void
    }

    let logins: [String]
    let emptyText: String
    let onRemove: (String) -> Void
    var add: Add?

    var body: some View {
        if logins.isEmpty {
            Text(emptyText).foregroundStyle(.secondary)
        }
        ForEach(logins, id: \.self) { login in
            RemovableRow(name: login) { onRemove(login) }
        }
        if let add {
            AddField(title: add.title, prompt: add.prompt, onAdd: add.onAdd)
        }
    }
}

/// A name with an optional secondary tag beside it and a link button, Remove unless `action` says otherwise.
struct RemovableRow: View {
    let name: String
    var tag: String?
    var action = "Remove"
    let onRemove: () -> Void

    var body: some View {
        HStack {
            Text(name)
            if let tag {
                Text(tag).font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            Button(action, action: onRemove).buttonStyle(.link)
        }
    }
}

/// The add-repos sheet: every unarchived repo you can reach that is not already in the list, grouped by owner and
/// narrowed by a search field, with a checkbox each. Picking a hidden team repo restores it.
private struct AddReposSheet: View {
    let model: AppModel
    @Environment(\.dismiss) private var dismiss
    @State private var search = ""
    @State private var picked = Set<String>()

    var body: some View {
        let groups = repoGroups(model.myRepos, excluding: model.effectiveRepos.map(\.name), search: search)
        VStack(alignment: .leading, spacing: 12) {
            Text("Add repos").font(.title3.weight(.semibold))
            TextField("Search", text: $search, prompt: Text("Filter by owner or name"))
                .textFieldStyle(.roundedBorder)
            Group {
                if model.isLoadingMyRepos {
                    ProgressView("Loading your repos…").frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if let error = model.myReposError {
                    VStack(spacing: 8) {
                        Text("Couldn't list your repos: \(error)").foregroundStyle(.red).font(.callout)
                        Button("Retry") { model.loadMyReposIfNeeded() }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if groups.isEmpty {
                    Text(search.isEmpty ? "No more repos to add." : "No repos match.")
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    List {
                        ForEach(groups) { group in
                            Section(group.owner) {
                                ForEach(group.repos, id: \.self) { repo in
                                    Toggle(repo, isOn: Binding(
                                        get: { picked.contains(repo) },
                                        set: { isOn in picked = isOn ? picked.union([repo]) : picked.subtracting([repo]) }
                                    ))
                                    .toggleStyle(.checkbox)
                                }
                            }
                        }
                    }
                }
            }
            .frame(minHeight: 320)
            HStack {
                Spacer()
                Button("Cancel", role: .cancel) { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button("Add \(picked.count)") {
                    model.addRepos(model.myRepos.filter(picked.contains))
                    dismiss()
                }
                .keyboardShortcut(.defaultAction)
                .disabled(picked.isEmpty)
            }
        }
        .padding(20)
        .frame(width: 440, height: 520)
        .onAppear { model.loadMyReposIfNeeded() }
    }
}

/// A picker that stays on "Choose…" and hands each pick to `onPick`; hidden when there is nothing to add.
struct AddPicker: View {
    let title: String
    let options: [String]
    let onPick: (String) -> Void

    var body: some View {
        if !options.isEmpty {
            Picker(title, selection: Binding(get: { "" }, set: { if !$0.isEmpty { onPick($0) } })) {
                Text("Choose…").tag("")
                ForEach(options, id: \.self) { Text($0).tag($0) }
            }
        }
    }
}

/// A text field with an Add button that hands the typed value to `onAdd` and clears itself.
struct AddField: View {
    let title: String
    let prompt: String
    let onAdd: (String) -> Void
    @State private var text = ""

    var body: some View {
        HStack {
            TextField(title, text: $text, prompt: Text(prompt))
                .onSubmit(add)
            Button("Add", action: add).disabled(text.trimmingCharacters(in: .whitespaces).isEmpty)
        }
    }

    private func add() {
        onAdd(text)
        text = ""
    }
}
