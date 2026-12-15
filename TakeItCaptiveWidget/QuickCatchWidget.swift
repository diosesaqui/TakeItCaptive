import SwiftUI
import WidgetKit
import AppIntents
import CaptiveCore

// MARK: - Store

/// How many caught thoughts wait in the Inbox, read from the App Group (the
/// same JSON `QuickCatchStore` writes in the app). Only the count is shown on
/// the widget, never a thought.
enum QuickCatchWidgetStore {
    /// Same values as `QuickCatchStore.appGroupID` and `.inboxKey` in the app.
    static let appGroupID = "group.com.Franchiz.TakeItCaptive"
    static let inboxKey = "quickcatch.inbox.v1"

    static func waitingCount() -> Int {
        guard let defaults = UserDefaults(suiteName: appGroupID),
              let data = defaults.data(forKey: inboxKey),
              let inbox = try? JSONDecoder().decode(QuickCatchInbox.self, from: data) else {
            return 0
        }
        return inbox.count
    }
}

// MARK: - Widget

/// Quick Catch on the Home Screen and Lock Screen: one tap opens the catch
/// screen with the keyboard up.
struct QuickCatchWidget: Widget {
    static let kind = "TakeItCaptiveQuickCatch"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: Self.kind, provider: QuickCatchProvider()) { entry in
            QuickCatchWidgetView(entry: entry)
        }
        .configurationDisplayName("Quick Catch")
        .description("Catch a thought in seconds. Answer it later.")
        .supportedFamilies([.systemSmall, .accessoryCircular, .accessoryRectangular])
    }
}

struct QuickCatchEntry: TimelineEntry {
    let date: Date
    let waiting: Int
}

struct QuickCatchProvider: TimelineProvider {
    func placeholder(in context: Context) -> QuickCatchEntry {
        QuickCatchEntry(date: Date(), waiting: 0)
    }

    func getSnapshot(in context: Context, completion: @escaping (QuickCatchEntry) -> Void) {
        completion(QuickCatchEntry(date: Date(), waiting: context.isPreview ? 0 : QuickCatchWidgetStore.waitingCount()))
    }

    /// The count changes only when the app or the App Shortcut saves, and
    /// both reload the widget then, so the timeline asks for no more.
    func getTimeline(in context: Context, completion: @escaping (Timeline<QuickCatchEntry>) -> Void) {
        let entry = QuickCatchEntry(date: Date(), waiting: QuickCatchWidgetStore.waitingCount())
        completion(Timeline(entries: [entry], policy: .never))
    }
}

struct QuickCatchWidgetView: View {
    let entry: QuickCatchEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        content
            .widgetURL(QuickCatchLink.widgetURL)
    }

    @ViewBuilder
    private var content: some View {
        switch family {
        case .accessoryCircular:
            Image(systemName: "bolt.shield.fill")
                .font(.system(size: 22, weight: .semibold))
                .accessibilityLabel(Text("Catch a thought"))
                .containerBackground(for: .widget) { AccessoryWidgetBackground() }
        case .accessoryRectangular:
            VStack(alignment: .leading, spacing: 2) {
                Label("Catch a thought", systemImage: "bolt.shield.fill")
                    .font(.headline)
                waitingLine
                    .font(.caption)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .containerBackground(for: .widget) { Color.clear }
        default:
            VStack(alignment: .leading, spacing: 6) {
                Image(systemName: "bolt.shield.fill")
                    .font(.system(size: 24, weight: .semibold))
                    .foregroundStyle(SkyWidgetPalette.gold)
                    .accessibilityHidden(true)
                Spacer(minLength: 0)
                Text("Catch a thought")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(.white)
                waitingLine
                    .font(.system(size: 12))
                    .foregroundStyle(.white.opacity(0.75))
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .containerBackground(for: .widget) { SkyWidgetBackground(stage: .breaking) }
        }
    }

    @ViewBuilder
    private var waitingLine: some View {
        if entry.waiting > 0 {
            Text("\(entry.waiting) waiting")
        } else {
            Text("Answer it later")
        }
    }
}

// MARK: - Control Center (iOS 18)

/// Quick Catch in Control Center, on the Lock Screen and on the Action
/// button (as a control). Opens the catch screen.
@available(iOS 18.0, *)
struct QuickCatchControl: ControlWidget {
    static let kind = "TakeItCaptiveQuickCatchControl"

    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: Self.kind) {
            ControlWidgetButton(action: OpenURLIntent(QuickCatchLink.controlURL)) {
                Label("Catch a thought", systemImage: "bolt.shield.fill")
            }
        }
        .displayName("Catch a thought")
        .description("Opens Quick Catch so you can catch a thought in seconds.")
    }
}
