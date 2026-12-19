import SwiftUI
import WidgetKit

/// Verse of the day on the Home Screen and Lock Screen. Same rotation as the app
/// (VerseOfDay in Domain.swift); texts come from votd.json bundled with the widget.
struct VerseEntry: TimelineEntry {
    let date: Date
    let reference: String
    let text: String
    let url: URL
}

enum WidgetVerses {
    static let texts: [String: String] = {
        guard let url = Bundle.main.url(forResource: "votd", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let map = try? JSONDecoder().decode([String: String].self, from: data) else { return [:] }
        return map
    }()

    static func entry(for date: Date) -> VerseEntry {
        let ref = VerseOfDay.reference(for: date)
        let verse = ref.verse ?? 1
        let text = texts["\(ref.book.number):\(ref.chapter):\(verse)"] ?? "Open Bible Daily to read today's verse."
        let url = URL(string: "bibledaily://read?book=\(ref.book.number)&chapter=\(ref.chapter)&verse=\(verse)")!
        return VerseEntry(date: date, reference: ref.label(), text: text, url: url)
    }
}

struct VerseProvider: TimelineProvider {
    func placeholder(in context: Context) -> VerseEntry { WidgetVerses.entry(for: Date()) }

    func getSnapshot(in context: Context, completion: @escaping (VerseEntry) -> Void) {
        completion(WidgetVerses.entry(for: Date()))
    }

    /// One entry now and one at each of the next 7 local midnights.
    func getTimeline(in context: Context, completion: @escaping (Timeline<VerseEntry>) -> Void) {
        let cal = Calendar.current
        let now = Date()
        var entries = [WidgetVerses.entry(for: now)]
        var midnight = cal.startOfDay(for: now)
        for _ in 0..<7 {
            midnight = cal.date(byAdding: .day, value: 1, to: midnight)!
            entries.append(WidgetVerses.entry(for: midnight))
        }
        completion(Timeline(entries: entries, policy: .atEnd))
    }
}

struct VerseWidgetView: View {
    let entry: VerseEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        Group {
            switch family {
            case .accessoryRectangular:
                VStack(alignment: .leading, spacing: 1) {
                    Text(entry.reference).font(.headline).widgetAccentable()
                    Text(entry.text).font(.caption).lineLimit(3)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            case .accessoryInline:
                Text("\(entry.reference): \(entry.text)")
            default:
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 4) {
                        Image(systemName: "book.fill").font(.caption2)
                        Text("Verse of the day").font(.caption2.weight(.semibold))
                    }
                    .foregroundStyle(.secondary)
                    Text(entry.text)
                        .font(family == .systemSmall ? .footnote : .subheadline)
                        .italic()
                        .minimumScaleFactor(0.7)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    Text(entry.reference).font(.caption.weight(.bold))
                }
            }
        }
        .containerBackground(for: .widget) { Color(.systemBackground) }
        .widgetURL(entry.url)
    }
}

struct VerseOfDayWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "VerseOfDay", provider: VerseProvider()) { entry in
            VerseWidgetView(entry: entry)
        }
        .configurationDisplayName("Verse of the Day")
        .description("A new Bible verse every day. Tap to read it in context.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular, .accessoryInline])
    }
}

@main
struct BibleDailyWidgets: WidgetBundle {
    var body: some Widget {
        VerseOfDayWidget()
    }
}
