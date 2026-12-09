import ReviewQueueCore
import SwiftUI

@main
struct ReviewQueueApp: App {
    @NSApplicationDelegateAdaptor private var delegate: AppDelegate
    @State private var model: AppModel

    init() {
        if ScreenshotStage.isEnabled {
            let demo = AppModel(demo: DemoData(now: Date()))
            _model = State(initialValue: demo)
            ScreenshotStage.start(demo)
        } else {
            _model = State(initialValue: AppModel())
        }
    }

    var body: some Scene {
        MenuBarExtra(isInserted: .constant(!ScreenshotStage.isEnabled)) {
            MenuView(model: model)
        } label: {
            QueueMenuBarLabel(model: model)
        }
        .menuBarExtraStyle(.window)

        MenuBarExtra(isInserted: .constant(!ScreenshotStage.isEnabled)) {
            MyPrsMenuView(model: model)
        } label: {
            MyPrsMenuBarLabel(model: model)
        }
        .menuBarExtraStyle(.window)

        Settings {
            SettingsView(model: model, maxHeight: ScreenshotStage.isEnabled ? .infinity : 700)
        }

        Window("Review statistics", id: StatsView.windowId) {
            StatsView(model: model)
        }
        .defaultSize(width: StatsContent.width, height: 780)
        .windowResizability(.contentMinSize)
        .defaultLaunchBehavior(.suppressed)
    }
}

/// Keeps the app running when its last window closes. With a `Window` scene in the app, SwiftUI otherwise terminates
/// once that window closes, which for a menu bar app means closing Review statistics quits it.
final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }
}

/// The review queue's pill, from the High priority and Needs review counts.
struct QueueMenuBarLabel: View {
    let model: AppModel

    var body: some View {
        MenuBarLabel.queue(high: model.lists[.high]?.shown.count ?? 0, needs: model.lists[.needs]?.shown.count ?? 0)
    }
}

/// The My PRs pill, from the Needs you, Ready to merge, Waiting on reviewers and Behind main counts.
struct MyPrsMenuBarLabel: View {
    let model: AppModel

    var body: some View {
        let lists = model.myLists
        MenuBarLabel.myPrs(
            needsYou: lists[.needsYou]?.shown.count ?? 0,
            ready: lists[.ready]?.shown.count ?? 0,
            waiting: lists[.waiting]?.shown.count ?? 0,
            behind: lists[.behind]?.shown.count ?? 0
        )
    }
}

/// A menu bar label showing `pill` drawn to an image, since a MenuBarExtra label renders SwiftUI views as monochrome
/// templates and drops colour. Coloured tones opt out of templating; `idle` keeps it so the menu bar tints it like its
/// own items. `fallback` is used if rendering fails.
///
/// The image carries 1x and 2x reps and is cached per pill, so `body` never reads the display scale and hands back the
/// same `NSImage` while the counts hold. A fresh image on every backing change resizes the status item, which changes
/// the backing again and spins the main thread until the scene XPC overflows and the app aborts.
struct MenuBarLabel: View {
    let pill: MenuBarPill
    let fallback: String

    private static var images: [MenuBarPill: NSImage] = [:]
    private static let imageCacheLimit = 64

    /// The review queue's pill: High priority and Needs review counts, coloured by `menuTone`.
    static func queue(high: Int, needs: Int) -> MenuBarLabel {
        let counts = high > 0 ? "\(high)! · \(needs)" : "\(needs)"
        return MenuBarLabel(
            pill: MenuBarPill(
                icon: high > 0 ? "exclamationmark.bubble.fill" : "checklist",
                text: high > 0 || needs > 0 ? counts : nil,
                tone: menuTone(high: high, needs: needs)
            ),
            fallback: counts
        )
    }

    /// The My PRs pill: a person icon and the Needs you count, coloured by `myMenuTone`.
    static func myPrs(needsYou: Int, ready: Int, waiting: Int, behind: Int) -> MenuBarLabel {
        MenuBarLabel(
            pill: MenuBarPill(
                icon: needsYou > 0 ? "person.crop.circle.badge.exclamationmark" : "person.crop.circle",
                text: needsYou > 0 ? "\(needsYou)" : nil,
                tone: myMenuTone(needsYou: needsYou, ready: ready, waiting: waiting, behind: behind)
            ),
            fallback: "Mine \(needsYou)"
        )
    }

    var body: some View {
        if let image {
            Image(nsImage: image)
        } else {
            Text(fallback)
        }
    }

    /// The pill's image, rendered on first use and shared by every label with an equal pill. Nil if rendering fails,
    /// which is not cached so the next evaluation retries.
    var image: NSImage? {
        if let cached = Self.images[pill] { return cached }
        guard let image = Self.render(pill) else { return nil }
        if Self.images.count >= Self.imageCacheLimit { Self.images.removeAll() }
        Self.images[pill] = image
        return image
    }

    /// Draws `pill` at 1x and 2x into one image sized in points from the 2x render, so a Retina menu bar gets the same
    /// pixels as a direct 2x render and a 1x bar picks its own rep.
    private static func render(_ pill: MenuBarPill) -> NSImage? {
        let reps = [1.0, 2.0].compactMap { scale -> NSBitmapImageRep? in
            let renderer = ImageRenderer(content: pill)
            renderer.scale = scale
            return renderer.cgImage.map(NSBitmapImageRep.init(cgImage:))
        }
        guard reps.count == 2 else { return nil }
        let size = NSSize(width: CGFloat(reps[1].pixelsWide) / 2, height: CGFloat(reps[1].pixelsHigh) / 2)
        let image = NSImage(size: size)
        for rep in reps {
            rep.size = size
            image.addRepresentation(rep)
        }
        image.isTemplate = pill.tone == .idle
        return image
    }
}

/// The pill itself: an SF Symbol and optional counts in white on a softly graded green, amber or red capsule by `tone`,
/// with a faint inner highlight. Solid colours only, since glass does not render offscreen in `ImageRenderer`; `idle`
/// stands in for glass with a faint outlined capsule drawn for template tinting, where only alpha survives.
struct MenuBarPill: View, Hashable {
    let icon: String
    let text: String?
    let tone: MenuTone

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: icon)
            if let text {
                Text(text).monospacedDigit()
            }
        }
        .font(.system(size: 12, weight: .semibold, design: .rounded))
        .foregroundStyle(tone == .idle ? .black : .white)
        .padding(.horizontal, 8)
        .frame(height: 18)
        .background(Capsule().fill(background))
        .overlay(Capsule().strokeBorder(tone == .idle ? .black.opacity(0.35) : .white.opacity(0.25), lineWidth: 0.5))
    }

    private var background: AnyShapeStyle {
        switch tone {
        case .clear, .ready: AnyShapeStyle(Color(nsColor: .systemGreen).gradient)
        case .waiting: AnyShapeStyle(Color(nsColor: .systemOrange).gradient)
        case .urgent: AnyShapeStyle(Color(nsColor: .systemRed).gradient)
        case .idle: AnyShapeStyle(.black.opacity(0.12))
        }
    }
}
