import SwiftUI
import UIKit
import WidgetKit
import CaptiveCore

// MARK: - Widget

/// "Your sky": the player's storm sky on the Home Screen and the Lock Screen
/// (spec, "Storms return: notifications and widget"). It shows the still for
/// the current storm stage and one line ("Clear for 14 hours", "Clouds
/// gathering", "Storm building", "Storm raging"). A tap opens a round in the
/// app.
struct SkyWidget: Widget {
    static let kind = "TakeItCaptiveSky"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: Self.kind, provider: SkyProvider()) { entry in
            SkyWidgetView(entry: entry)
        }
        .configurationDisplayName("Your sky")
        .description("Your sky at a glance. Tap it to speak to the storm.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular, .accessoryCircular])
    }
}

// MARK: - Timeline

struct SkyEntry: TimelineEntry {
    let date: Date
    let state: SkyState
    /// Whole hours of clear sky left; nil unless the sky is clear.
    let clearHoursLeft: Int?
}

enum SkyTimeline {
    /// One entry for each date the sky can change at: now, every hour while
    /// it is clear, and each threshold after that (all from
    /// `StormSky.timelineDates`).
    static func entries(lastSpokenAt: Date?, now: Date) -> [SkyEntry] {
        let dates = StormSky.timelineDates(lastSpokenAt: lastSpokenAt, now: now)
        let entries = dates.map { date in
            SkyEntry(date: date,
                     state: StormSky.state(lastSpokenAt: lastSpokenAt, now: date),
                     clearHoursLeft: StormSky.clearHoursLeft(lastSpokenAt: lastSpokenAt, now: date))
        }
        if entries.isEmpty {
            return [SkyEntry(date: now,
                             state: StormSky.state(lastSpokenAt: lastSpokenAt, now: now),
                             clearHoursLeft: StormSky.clearHoursLeft(lastSpokenAt: lastSpokenAt, now: now))]
        }
        return entries
    }

    /// After the raging entry (or with no storm played yet) nothing changes
    /// until the app saves a new win, and the app reloads the widget itself
    /// then (`StormProgressStore.update`), so the timeline asks for no more.
    static func policy(for entries: [SkyEntry]) -> TimelineReloadPolicy {
        switch entries.last?.state {
        case .raging?, .firstStorm?:
            return .never
        default:
            return .atEnd
        }
    }
}

struct SkyProvider: TimelineProvider {
    func placeholder(in context: Context) -> SkyEntry {
        SkyEntry(date: Date(), state: .clear(until: Date().addingTimeInterval(14 * 3600)), clearHoursLeft: 14)
    }

    func getSnapshot(in context: Context, completion: @escaping (SkyEntry) -> Void) {
        let now = Date()
        let lastSpokenAt = SkyWidgetStore.progress().lastSpokenAt
        let entry = SkyTimeline.entries(lastSpokenAt: lastSpokenAt, now: now).first
            ?? placeholder(in: context)
        completion(entry)
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<SkyEntry>) -> Void) {
        let lastSpokenAt = SkyWidgetStore.progress().lastSpokenAt
        let entries = SkyTimeline.entries(lastSpokenAt: lastSpokenAt, now: Date())
        completion(Timeline(entries: entries, policy: SkyTimeline.policy(for: entries)))
    }
}

// MARK: - Words

enum SkyWidgetCopy {
    static func line(for entry: SkyEntry) -> Text {
        switch entry.state {
        case .firstStorm:
            return Text("Face your first storm")
        case .clear:
            let hours = max(1, entry.clearHoursLeft ?? 24)
            return Text("Clear for \(hours) hours")
        case .gathering:
            return Text("Clouds gathering")
        case .building:
            return Text("Storm building")
        case .raging:
            return Text("Storm raging")
        }
    }

    static func symbol(for state: SkyState) -> String {
        switch state {
        case .firstStorm: return "cloud.bolt.fill"
        case .clear: return "sun.max.fill"
        case .gathering: return "cloud.fill"
        case .building: return "cloud.rain.fill"
        case .raging: return "cloud.bolt.rain.fill"
        }
    }

    static func isGolden(_ state: SkyState) -> Bool {
        switch state {
        case .clear, .firstStorm: return true
        case .gathering, .building, .raging: return false
        }
    }
}

// MARK: - Views

struct SkyWidgetView: View {
    let entry: SkyEntry

    @Environment(\.widgetFamily) private var family

    var body: some View {
        content
            .widgetURL(SkyWidgetLinks.stormURL)
    }

    @ViewBuilder
    private var content: some View {
        switch family {
        case .accessoryRectangular:
            rectangular
                .containerBackground(for: .widget) { Color.clear }
        case .accessoryCircular:
            circular
                .containerBackground(for: .widget) { AccessoryWidgetBackground() }
        case .systemMedium:
            home(showsHint: true)
                .containerBackground(for: .widget) { SkyWidgetBackground(stage: entry.state.stage) }
        default:
            home(showsHint: false)
                .containerBackground(for: .widget) { SkyWidgetBackground(stage: entry.state.stage) }
        }
    }

    // Home Screen, small and medium.
    private func home(showsHint: Bool) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Image(systemName: SkyWidgetCopy.symbol(for: entry.state))
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(SkyWidgetCopy.isGolden(entry.state) ? SkyWidgetPalette.gold : Color.white)
                .accessibilityHidden(true)
            Spacer(minLength: 0)
            SkyWidgetCopy.line(for: entry)
                .font(.system(size: showsHint ? 20 : 17, weight: .semibold))
                .foregroundStyle(Color.white)
                .lineLimit(2)
                .minimumScaleFactor(0.75)
            if showsHint {
                Text("Tap to speak to it")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(Color.white.opacity(0.82))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .shadow(color: Color.black.opacity(0.35), radius: 4, x: 0, y: 1)
        .accessibilityElement(children: .combine)
    }

    // Lock Screen, rectangular.
    private var rectangular: some View {
        HStack(spacing: 8) {
            Image(systemName: SkyWidgetCopy.symbol(for: entry.state))
                .font(.system(size: 22, weight: .semibold))
                .widgetAccentable()
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                Text("Your sky")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                SkyWidgetCopy.line(for: entry)
                    .font(.system(size: 15, weight: .semibold))
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    // Lock Screen, circular: the symbol, and the hours left while clear.
    private var circular: some View {
        VStack(spacing: 1) {
            Image(systemName: SkyWidgetCopy.symbol(for: entry.state))
                .font(.system(size: 18, weight: .semibold))
                .widgetAccentable()
            if case .clear = entry.state, let hours = entry.clearHoursLeft {
                Text(verbatim: "\(hours)")
                    .font(.system(size: 12, weight: .semibold))
                    .monospacedDigit()
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(SkyWidgetCopy.line(for: entry))
    }
}

/// The still for the stage from the widget's asset catalog
/// (`sky_storm_stage1_gathering` and so on), or a drawn sky until the stills
/// are added. Keep the widget stills small (about 1000 px on the long side,
/// JPEG): WidgetKit refuses to draw very large images.
struct SkyWidgetBackground: View {
    let stage: StormStage

    var body: some View {
        ZStack {
            if let image = UIImage(named: stage.stillName) {
                Color.clear
                    .overlay {
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFill()
                    }
                    .clipped()
            } else {
                LinearGradient(colors: SkyWidgetPalette.colors(for: stage), startPoint: .top, endPoint: .bottom)
                if stage == .breaking {
                    RadialGradient(colors: [SkyWidgetPalette.goldLight.opacity(0.6),
                                            SkyWidgetPalette.gold.opacity(0.2),
                                            SkyWidgetPalette.gold.opacity(0)],
                                   center: UnitPoint(x: 0.5, y: 0.85),
                                   startRadius: 0,
                                   endRadius: 180)
                }
            }
            // Keeps the white line readable on any still.
            LinearGradient(colors: [Color.black.opacity(0), Color.black.opacity(0.5)],
                           startPoint: .center, endPoint: .bottom)
        }
    }
}

/// The app's sky colors (same values as `SkyBackdropGradient` in the app).
enum SkyWidgetPalette {
    static let gold = rgb(0xF5B742)
    static let goldLight = rgb(0xFFE3A1)

    static func colors(for stage: StormStage) -> [Color] {
        switch stage {
        case .raging:
            return [rgb(0x05070C), rgb(0x121823), rgb(0x232B37)]
        case .building:
            return [rgb(0x262F3D), rgb(0x3F4D61), rgb(0x5A6A7E)]
        case .gathering:
            return [rgb(0x4E5763), rgb(0x707986), rgb(0x939BA6)]
        case .breaking:
            return [rgb(0x26336A), rgb(0x8C6A5A), rgb(0xE8A657), rgb(0xF8D58C)]
        }
    }

    static func rgb(_ hex: UInt32) -> Color {
        Color(.sRGB,
              red: Double((hex >> 16) & 0xFF) / 255,
              green: Double((hex >> 8) & 0xFF) / 255,
              blue: Double(hex & 0xFF) / 255,
              opacity: 1)
    }
}

// MARK: - Previews

#Preview(as: .systemSmall) {
    SkyWidget()
} timeline: {
    SkyEntry(date: .now, state: .clear(until: .now.addingTimeInterval(14 * 3600)), clearHoursLeft: 14)
    SkyEntry(date: .now, state: .gathering, clearHoursLeft: nil)
    SkyEntry(date: .now, state: .building, clearHoursLeft: nil)
    SkyEntry(date: .now, state: .raging, clearHoursLeft: nil)
    SkyEntry(date: .now, state: .firstStorm, clearHoursLeft: nil)
}
