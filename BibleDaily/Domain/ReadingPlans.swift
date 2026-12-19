import Foundation

struct ChapterRef: Hashable, Codable {
    let book: Int
    let chapter: Int
}

/// A reading plan: the chapters of some books split evenly over a number of days.
struct ReadingPlan: Identifiable, Hashable {
    let id: String
    let title: String
    let summary: String
    let days: [[ChapterRef]]

    var dayCount: Int { days.count }
    var chapterCount: Int { days.reduce(0) { $0 + $1.count } }

    /// "Matthew 1–3" or "Matthew 28, Mark 1–2".
    func label(day: Int, translation: Translation = Translations.default) -> String {
        ReadingPlans.label(days[day - 1], translation: translation)
    }
}

enum ReadingPlans {
    static let all: [ReadingPlan] = [
        make("gospels-30", "The Gospels in 30 days",
             "Read Matthew, Mark, Luke and John, about three chapters a day.", books: 40...43, days: 30),
        make("psalms-30", "Psalms in 30 days",
             "Pray through all 150 psalms, five a day.", books: 19...19, days: 30),
        make("proverbs-31", "Proverbs in a month",
             "One chapter of wisdom for each day of the month.", books: 20...20, days: 31),
        make("nt-90", "New Testament in 90 days",
             "From Matthew to Revelation in three months, about three chapters a day.", books: 40...66, days: 90),
        make("bible-365", "The Bible in a year",
             "All 66 books from Genesis to Revelation, three to four chapters a day.", books: 1...66, days: 365),
    ]

    static func plan(_ id: String) -> ReadingPlan? { all.first { $0.id == id } }

    static func chapters(books: ClosedRange<Int>) -> [ChapterRef] {
        books.flatMap { b in (1...Books.book(b).chapters).map { ChapterRef(book: b, chapter: $0) } }
    }

    /// Splits chapters into `days` consecutive groups whose sizes differ by at most one.
    static func split(_ chapters: [ChapterRef], days: Int) -> [[ChapterRef]] {
        let n = chapters.count
        return (0..<days).map { i in Array(chapters[(i * n / days)..<((i + 1) * n / days)]) }
    }

    static func label(_ chapters: [ChapterRef], translation: Translation = Translations.default) -> String {
        var parts: [String] = []
        var i = 0
        while i < chapters.count {
            let start = chapters[i]
            var end = start
            while i + 1 < chapters.count, chapters[i + 1].book == start.book, chapters[i + 1].chapter == end.chapter + 1 {
                i += 1
                end = chapters[i]
            }
            let name = translation.bookName(Books.book(start.book))
            parts.append(start.chapter == end.chapter ? "\(name) \(start.chapter)" : "\(name) \(start.chapter)–\(end.chapter)")
            i += 1
        }
        return parts.joined(separator: ", ")
    }

    private static func make(_ id: String, _ title: String, _ summary: String, books: ClosedRange<Int>, days: Int) -> ReadingPlan {
        ReadingPlan(id: id, title: title, summary: summary, days: split(chapters(books: books), days: days))
    }
}

/// Saved plan progress and the reading streak (UserDefaults, on this device only).
@MainActor
final class PlanStore: ObservableObject {
    struct Progress: Codable, Equatable {
        var startedAt: Date
        var completedDays: Set<Int>
    }

    @Published private(set) var activePlanId: String?
    @Published private(set) var progress: [String: Progress] = [:]
    /// Days (yyyy-MM-dd, local) on which at least one plan day was completed.
    @Published private(set) var readingDays: Set<String> = []

    private let d = UserDefaults.standard
    private let key = "readingPlans.v1"

    private struct Saved: Codable {
        var activePlanId: String?
        var progress: [String: Progress]
        var readingDays: Set<String>
    }

    init(reset: Bool = false) {
        if reset { d.removeObject(forKey: key) }
        if let data = d.data(forKey: key), let s = try? JSONDecoder().decode(Saved.self, from: data) {
            activePlanId = s.activePlanId
            progress = s.progress
            readingDays = s.readingDays
        }
    }

    var activePlan: ReadingPlan? { activePlanId.flatMap(ReadingPlans.plan) }

    func isStarted(_ plan: ReadingPlan) -> Bool { progress[plan.id] != nil }
    func completed(_ plan: ReadingPlan) -> Set<Int> { progress[plan.id]?.completedDays ?? [] }
    func isDone(_ plan: ReadingPlan, day: Int) -> Bool { completed(plan).contains(day) }

    /// First day not yet completed (nil when the plan is finished).
    func nextDay(_ plan: ReadingPlan) -> Int? { (1...plan.dayCount).first { !isDone(plan, day: $0) } }

    func start(_ plan: ReadingPlan, now: Date = Date()) {
        if progress[plan.id] == nil { progress[plan.id] = Progress(startedAt: now, completedDays: []) }
        activePlanId = plan.id
        save()
    }

    func stop(_ plan: ReadingPlan) {
        progress[plan.id] = nil
        if activePlanId == plan.id { activePlanId = nil }
        save()
    }

    func toggle(_ plan: ReadingPlan, day: Int, now: Date = Date()) {
        if progress[plan.id] == nil { start(plan, now: now) }
        if progress[plan.id]!.completedDays.contains(day) {
            progress[plan.id]!.completedDays.remove(day)
        } else {
            progress[plan.id]!.completedDays.insert(day)
            readingDays.insert(Self.dayKey(now))
        }
        save()
    }

    /// Consecutive days with plan reading, ending today (or yesterday, so a streak isn't lost before today's reading).
    func streak(now: Date = Date(), calendar: Calendar = .current) -> Int {
        var day = calendar.startOfDay(for: now)
        if !readingDays.contains(Self.dayKey(day, calendar)) {
            day = calendar.date(byAdding: .day, value: -1, to: day)!
        }
        var count = 0
        while readingDays.contains(Self.dayKey(day, calendar)) {
            count += 1
            day = calendar.date(byAdding: .day, value: -1, to: day)!
        }
        return count
    }

    static func dayKey(_ date: Date, _ calendar: Calendar = .current) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year!, c.month!, c.day!)
    }

    private func save() {
        let s = Saved(activePlanId: activePlanId, progress: progress, readingDays: readingDays)
        if let data = try? JSONEncoder().encode(s) { d.set(data, forKey: key) }
    }
}
