# Review Queue for macOS

A menu bar app with two menu bar items in one process:

<p>
<img width="49%" alt="Review queue menu" src="docs/images/review-queue.png" />
<img width="49%" alt="My PRs menu" src="docs/images/my-prs.png" />
</p>

- **Review queue**: teammates' open GitHub PRs that are waiting on your review, grouped into High priority, Needs review, Waiting on author, Approved by you, Drafts and Low priority. It is a native port of the `review-queue` Claude Code mod: the same GitHub queries, block rules, card details and settings, plus notifications.
- **My PRs**: your own open PRs across every org, grouped by what they need from you, with notifications on review activity, CI, conflicts and merges.

Each card's GitHub Review and Linear Review buttons open those pages; the link icon beside each copies its URL to the clipboard instead, and the one beside the story ID copies the ID.

Both share one settings window, one Linear sign-in, the refresh timer, the loud alert sound, launch at login and the notifier.

## Requirements

- macOS 26 or later, Xcode with Swift 6.
- [`gh`](https://cli.github.com) signed in with the `repo` and `read:org` scopes (`gh auth refresh -s repo,read:org`). The app reads the token once with `gh auth token`, looking on `PATH`, then in `/opt/homebrew/bin` and `/usr/local/bin`, and reads it again whenever GitHub answers 401.
- Optional: sign in with Linear from Settings. Without it, cards have no Linear Review button.

## Build and run

```sh
make test   # swift test
make app    # release build, assembles build/ReviewQueue.app and code-signs it
make run    # make app, then open it
make install  # make app, replace /Applications/ReviewQueue.app and relaunch it
make screenshots  # make app, then capture both menus, every Settings tab and the statistics window on demo data to docs/images
```

`make screenshots` launches the app with `--screenshots <shot>`, which swaps in built-in fake data (no network, disk, Keychain or notifications) and shows one screen per run. It brings each run to the front through System Events, since Liquid Glass only draws its tints in the active app, so the terminal needs Automation access to System Events and Screen Recording access for `screencapture`. Run it on a Retina display for 2x images.

### Build it yourself

You need macOS 26 or later, Xcode 26 or later (for the Liquid Glass APIs and Swift 6), and the GitHub CLI signed in with the `repo` and `read:org` scopes (`gh auth login`, then `gh auth refresh -s read:org`). Clone the repo and run `make install`. Then open Settings, choose your GitHub teams (or add repos directly), allow notifications and, optionally, sign in with Linear.

`make app` signs ad-hoc by default, which is enough for an app you build and run on your own Mac. To sign with a certificate, pass it: `make app IDENTITY="Apple Development: you@example.com (TEAMID)"`. Share the repo rather than a built app: a downloaded, non-notarised app is blocked by Gatekeeper unless it is signed with a Developer ID and notarised.

Run `make install` before turning on Launch at login, since `SMAppService` registers the bundle at its current path.

## Using it

Open Settings from the review queue's menu bar window and pick your GitHub teams. Their repos (owned or writable, your choice) are the starting list; under Repositories you can remove any of them or add any other repo you can reach with Add repos…, a searchable list grouped by org. New team repos join the list by themselves, while a removed team repo stays under Hidden until you restore it. Open PRs in the resulting repos make up the queue, minus your own PRs and bot PRs (unless you list the bot under Allowed bot authors). Both lists refresh together every 15 minutes by default (5, 10, 15, 30 or 60), on wake from sleep, and when you open either menu with data older than the interval. A failure in one list shows on its own menu and leaves the other untouched.

Each review queue block has a group-by menu beside its chevron: Age, Author or Story. Age, the default, is the plain list in the block's sort, paged 10 at a time. Author and Story show one collapsed row per author or per story id (the one shown on the card) with its PR count, ordered by the block's sort, and each row opens to all of its PRs unpaged. PRs without a story id sit together under "No story" at the end. The choice is saved per block.

Settings are stored as JSON in `~/Library/Application Support/nz.anthonykyle.ReviewQueue/`, next to the notification seen-state of both menus, the Done marks, the acknowledged My PRs comments, the Linear lookup cache, the review statistics history and the registered Linear OAuth client id. The Linear OAuth tokens live in the Keychain.

### Settings

The settings window has three tabs, and each menu's Settings button opens its own:

<p>
<img width="32%" alt="Review queue settings" src="docs/images/settings-review-queue.png" />
<img width="32%" alt="My PRs settings" src="docs/images/settings-my-prs.png" />
<img width="32%" alt="General settings" src="docs/images/settings-general.png" />
</p>

- **Review queue**: teams, repo access, the repo list (team repos, added repos and hidden team repos), allowed bot authors, per-block sort, approved-by-others and changes-requested-by-others inclusions, and pinned / muted authors, and the queue's notification rules.
- **My PRs**: excluded orgs and repos, bot comments, ignored commenters, notification rules and per-block sort.
- **General**: Linear sign-in, workspace slug and the sprint team for Review statistics, refresh interval, card details (shared by both menus), ignored CI sources, the loud alert sound with a Test button, and launch at login.

### Ignored CI sources

Some failing checks are not yours to fix, such as an org-wide Vercel integration your team does not deploy with. Click the speaker beside a failing check on any card to mute its source: the workflow (GitHub Actions), the CI app, or the bot that posted the status. Every check from that source then shows greyed as `(ignored)`, and stops counting as CI failing in both menus, their signals, reasons, blocks, pills and alerts. If nothing else fails, the PR reads as passing (or running while checks are pending). Click the speaker again, or use Remove in Settings › General, to count it again.

### Menu bar pills

Each menu bar item is a pill whose colour says what its list needs. The first rule that matches wins.

<p>
<img width="45%" alt="Review queue pill states on light and dark menu bars" src="docs/images/pills-review-queue.png" />
<img width="54%" alt="My PRs pill states on light and dark menu bars" src="docs/images/pills-my-prs.png" />
</p>

- **Review queue**: red with the High priority and Needs review counts while anything is High priority, amber with the Needs review count while anything needs review, green when neither has PRs.
- **My PRs**: red with the Needs you count while anything needs you, green while anything is in Ready to merge, amber while anything is waiting on reviewers or behind main, and glass otherwise (no open PRs, or only drafts). The glass pill is a monochrome template that the menu bar tints like its own icons.

## My PRs

Your open PRs come from a GitHub search (`is:open is:pr author:<you> archived:false`, paged), then a details pass in the same batches as the queue: reviews, review threads and issue comments, requested reviewers, CI checks, mergeability, merge state and review decision. Story ids and Linear review links work as in the queue, resolved in the same pass and cache.

PRs in an excluded org or `owner/name` repo are dropped before blocks and notifications. Add exclusions from the orgs and repos in the current results, or type one in.

A comment is **new** until you acknowledge it, unless it is yours, its author is on the ignored list, or it comes from a bot (`Bot` type, a `[bot]` login, or the known bot logins) while "Count bot comments" is off (it is on by default). Each card lists its new comments with **Open**, **No follow-up** (acknowledges that comment) and **Ignore <author>** (adds them to the ignored list; remove them in Settings). **Done**, shown only in Needs you, clears the PR's changes-requests and new comments until it next changes and acknowledges all its current comments. It is not hidden: with nothing else needing you it moves to the block it would otherwise be in, while failing CI or a conflict keeps it in Needs you. The first refresh after install acknowledges every existing comment, so only comments that arrive later count as new.

Blocks, in order:

1. **Needs you**: someone's latest decisive review is a changes-request on the current head (you haven't pushed since), there are new comments, CI is failing, or GitHub reports a conflict. Drafts land here too when any of these hold. The card's reason line says why, e.g. `Changes requested by alice · 2 new comments · CI failing · Conflict`.
2. **Ready to merge**: GitHub's review decision is approved, or someone approved and nobody's changes-request still stands.
3. **Waiting on reviewers**: every other non-draft PR.
4. **Behind main**: a PR that would be waiting on reviewers but whose branch GitHub reports as behind its base (`mergeStateStatus` `BEHIND`, only reported where branch protection requires up-to-date branches). Approved PRs that are behind stay in Ready to merge. Rows start collapsed.
5. **Drafts**.

Cards reuse the queue's card-detail toggles (waiting, approvals, changes-requests, comments, threads, CI, failing and neutral checks); the waiting line also lists requested reviewers. The menu bar pill takes its colour from these blocks; see [Menu bar pills](#menu-bar-pills).

## Review statistics

The chart button in the review queue's header opens a Review statistics window with how you review compared with your teams.

<p>
<img width="100%" alt="Review statistics window" src="docs/images/stats.png" />
</p>

- **Graph**: your reviews per day in the selected period only, headed `N reviews in <period>`. Sprint, Week and Month show a calendar of compact days in week rows, the date top-left and the count bottom-right; Quarter and Year show a GitHub-style heatmap with month labels, sized to the full width, each reviewed day showing its count. Weeks start on your calendar's first weekday, future days are outlined and empty, and hovering a day shows its count. The graph keeps the height of a six-week month whichever period is shown, so nothing below it moves. Cells are outlined in green with a fill that deepens over five steps; the scale comes from the quartiles of your busy days across the whole kept history, so a shade means the same in every period.
- **Period**: Sprint, Week, Month, Quarter or Year, which you can step back through (never into the future, nor past the year of kept history). Sprint appears once you are signed in to Linear and have chosen a sprint team in Settings › General: it follows that team's Linear cycles, shown as e.g. `Cycle 42 · 19 Nov – 2 Dec`, and is the default while a cycle is running; otherwise the window opens on Month. Cycles are fetched from Linear's MCP server each time the window opens; if that fails, Sprint is hidden and a note says why.
- **Metrics**: reviews done (each PR counts once per day you approve, request changes or comment on it), PRs approved, PRs with changes requested, PRs completed, response rate, first responses and PRs unblocked. **Response rate** is the share of review requests you answered within one business day (Saturdays and Sundays skipped; a request at the weekend counts from Monday 00:00). A request is yours when you are asked by name or one of your selected teams is asked, once per PR, from the later of the request and the PR becoming ready. A request that is removed, or a PR merged or closed, before you review and before it is due doesn't count either way; one still unreviewed after it is due is missed, and one not yet due is pending. The card shows how many you answered in time out of those due, how many you missed or have pending, and your own median time to respond, which is never ranked. **First responses** counts PRs you were asked on and gave the first review. Unblocked counts PRs you gave the first review to after they had waited 72 hours or more since ready. **PRs completed** counts PRs you merged (at the merge) or closed without merging (the last close, at that close), whoever opened them; a PR closed, reopened and merged counts once, as merged, and one with no named actor counts for no one. Its card splits merged from closed, its tooltip splits yours, teammates', others' and allowed bots' PRs, and Merged and Closed are also leaderboard columns and trend metrics. Reviews on your own PRs, bot reviews, and dismissed or pending reviews never count. PRs opened by bots that aren't in Settings › Review queue › Allowed bot authors are left out of every figure, the same list the queue uses.
- **Trend**: a line chart of one metric (picked from the menu beside the Trend | Leaderboard switch: any card's metric, or Your response time) over the periods leading up to the selected one: 12 cycles, weeks or months, 4 quarters, or every year the kept history reaches, never a period starting before it. You are the solid green line, broken where you had nothing to measure; the team median is dashed. The selected period is the last, larger point; a period still running is hollow and reads "so far" on hover, which shows the period, your value and the median. A thin orange line on its own right-hand axis shows the team's open PRs waiting for review at the end of each period (or now): open, ready, and with no review yet from anyone but the author or bots, skipping PRs from bots that aren't allowed.
- **Benchmark**: each metric shows the median and your rank among your chosen teams' members, counting only reviews in the queue's repos. Teammates with no reviews in the period count as zero; anyone with no request due is left out of the response-rate ranking. Below the cards, a **Trend | Leaderboard** switch (Trend by default, remembered in Settings) shows one panel: the trend chart, or a leaderboard listing everyone by name, sortable by any column (including Median response, which is never ranked), with your row highlighted.

History is fetched separately from the queue, only for the statistics window: every PR updated within the last year in the queue's repos (the same list as the queue), with its ready, merged and closed times, who merged it and who last closed it, review requests and their removals (people and teams; up to 100 such events) and up to 100 reviews. Team requests are matched to the selected teams' current members when stats are computed. It is cached in `review-history.json` (a cache from an older version is discarded and fetched again in full), so the window shows the last data straight away, and refreshes when opened if over an hour old, or with its Refresh button. Later refreshes only page back to just before the previous one. The first load can take a while on busy repos and shows its progress; if GitHub's API budget runs low or a repo fails, it keeps what it has and says so.

## Notifications

### Review queue

Evaluated after every refresh, counting only PRs a block actually shows (so PRs hidden as approved or changes-requested by others don't alert):

1. A PR newly in High priority sends a High alert.
2. While a PR stays in High priority it is re-announced on every refresh ("Repeat High priority reminders", on by default).
3. A PR newly in Needs review sends a normal alert.
4. A PR that newly requests your review sends a normal alert, unless it already alerted this refresh.

The first refresh after a fresh install records the queue and only sends High alerts. More than three normal alerts in one refresh collapse into one summary. Seen-state is persisted, so restarts don't re-announce.

Normal alerts use the default notification sound. High alerts are posted silent and the app plays the chosen sound from `/System/Library/Sounds` (Sosumi by default) three times at full volume itself, so Focus modes that mute notification sounds don't swallow it. The volume is relative to your system output volume. Clicking a notification opens the PR; the GitHub Review and Linear Review actions open those pages.

Each rule has its own toggle in Settings → Review queue; the sound picker and Test button are under General.

### My PRs

Evaluated after every refresh for PRs that aren't excluded. A PR marked done stays quiet about comments and reviews until it next changes, but still alerts on CI and conflicts:

1. New comments: one alert per PR with the count and the first new comment's author and text, following the bot and ignore rules above. Clicking it opens that comment.
2. A review approving the PR sends a normal alert; a review requesting changes sends a loud one, with the same self-played sound as High priority.
3. CI turning failing on the head commit (from passing, running or none) alerts once per head.
4. A PR becoming conflicting alerts once.
5. A PR that leaves your open list is looked up by node id; if someone other than you merged or closed it, you get `Merged by X` or `Closed by X`.

The first refresh after install records everything silently. More than three normal alerts in one refresh collapse into one summary; loud alerts are never collapsed. Every rule has a toggle in Settings → My PRs, all on by default.

## Linear review links

Linear review pages (`linear.app/<workspace>/review/<slug>`) cannot be derived from GitHub, so the app asks Linear's hosted MCP server (`https://mcp.linear.app/mcp`) for them with its diff-listing tool (`list_diffs`, looked up by name through `tools/list`). It speaks streamable-HTTP JSON-RPC directly (`initialize`, `notifications/initialized`, `tools/list`, `tools/call`). Each repo is read newest first for up to five pages of 20, and any PR still unseen is then looked up by number. Hits are cached for good; misses are retried after six hours.

### Sign in with Linear

Settings → Linear → **Sign in with Linear** runs OAuth against Linear's MCP authorization server. It replaces the old personal API key: a session authenticated with an API key is offered Linear's general tools but no diff tool, while OAuth-connected clients get `list_diffs`. The old API key Keychain item is deleted on first launch.

- The app registers itself as a public client (RFC 7591 dynamic registration, no secret) for a loopback redirect `http://127.0.0.1:<port>/callback`, and keeps the client id in Application Support. Sign-in reuses the last port when it is free; otherwise it binds a new one and registers again, since the redirect URI may be matched exactly.
- Your browser opens Linear's consent page (authorization code with PKCE S256, scope `read write`, resource `https://mcp.linear.app/mcp`). A one-shot listener on 127.0.0.1 takes the redirect, checks `state` and `iss`, and shows a "you can close this tab" page. It gives up after five minutes, or when you press Cancel.
- Access and refresh tokens are stored as one Keychain item. The access token is refreshed within 60 seconds of expiry, or after the MCP server answers 401 (the request is retried once). If Linear refuses the refresh, the tokens are deleted and the menu shows `Linear: sign in again`.
- **Sign out** deletes the tokens and revokes the refresh token with Linear, best effort.

If the signed-in session still gets no diff tool, the menu shows `Linear: Linear MCP offers no diff tool to this sign-in (…)` with the tool count, Review buttons stay hidden, and everything else keeps working. Story ids still link to `https://linear.app/<workspace>/issue/<ID>` when a review URL has revealed the workspace, or when you set the workspace slug in Settings; otherwise they show as plain text.

## Contributing

Issues and pull requests are welcome; see [CONTRIBUTING.md](CONTRIBUTING.md). Pull requests into `main` need an approving review from a code owner.

## License

[MIT](LICENSE) © 2026 Anthony Suarez-McGrath
