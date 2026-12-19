import XCTest
@testable import BibleDaily

final class ReferenceParserTests: XCTestCase {
    private func check(_ input: String, _ book: String, _ chapter: Int, _ verse: Int? = nil, _ end: Int? = nil,
                       file: StaticString = #filePath, line: UInt = #line) {
        guard let r = ReferenceParser.parse(input) else { return XCTFail("Could not parse \(input)", file: file, line: line) }
        XCTAssertEqual(r.book.name, book, input, file: file, line: line)
        XCTAssertEqual(r.chapter, chapter, input, file: file, line: line)
        XCTAssertEqual(r.verse, verse, input, file: file, line: line)
        XCTAssertEqual(r.verseEnd, end, input, file: file, line: line)
    }

    func testJohnFullAndAbbreviated() {
        check("John 3:16", "John", 3, 16)
        check("Jn 3:16", "John", 3, 16)
        check("jn3:16", "John", 3, 16)
        check("Jhn 3.16", "John", 3, 16)
        check("  john   3 : 16 ", "John", 3, 16)
    }

    func testPsalmsAndChapters() {
        check("Psalm 23", "Psalms", 23)
        check("Psalms 23", "Psalms", 23)
        check("Ps 23:1", "Psalms", 23, 1)
        check("Psalm 119:105", "Psalms", 119, 105)
    }

    func testNumberedBooksAndRanges() {
        check("1 Cor 13:4-7", "1 Corinthians", 13, 4, 7)
        check("II Kings 2", "2 Kings", 2)
        check("First John 4:19", "1 John", 4, 19)
        check("Song of Solomon 2:1", "Song of Solomon", 2, 1)
        check("Rev.22.21", "Revelation", 22, 21)
        check("Phil 4:13", "Philippians", 4, 13)
        check("Is 53", "Isaiah", 53)
    }

    func testWordsAreNotReferences() {
        XCTAssertNil(ReferenceParser.parse("love"))
        XCTAssertNil(ReferenceParser.parse("is"))
        XCTAssertNil(ReferenceParser.parse("born anew"))
        XCTAssertNil(ReferenceParser.parse("John 22"))
        XCTAssertNil(ReferenceParser.parse("Psalm 151"))
        XCTAssertEqual(ReferenceParser.parse("Job")?.bookOnly, true)
    }

    func testLabels() {
        XCTAssertEqual(ReferenceParser.parse("jn 3:16")?.label(), "John 3:16")
        XCTAssertEqual(ReferenceParser.parse("1 cor 13:4-7")?.label(), "1 Corinthians 13:4-7")
    }
}

final class SearchAndShareTests: XCTestCase {
    func testNormalizeMatchesDatabaseRules() {
        XCTAssertEqual(SearchText.normalize("“For God so loved the world,"), "for god so loved the world")
        XCTAssertEqual(SearchText.normalize("Don’t marvel"), "dont marvel")
    }

    func testQueryBuildsWordAndPhraseConditions() {
        let q = TextQuery.parse("Love one another")!
        XCTAssertEqual(q.terms, ["love", "one", "another"])
        XCTAssertFalse(q.exactPhraseOnly)
        XCTAssertEqual(q.sql(translationId: "WEB", limit: 5).args, ["WEB", "% love%", "% one%", "% another%", "% love one another%"])
        XCTAssertTrue(TextQuery.parse("\"born anew\"")!.exactPhraseOnly)
        XCTAssertNil(TextQuery.parse(" ?! "))
    }

    func testShareTextIncludesReferenceAndTranslation() {
        XCTAssertEqual(ShareText.format(text: "For God so loved the world…", reference: "John 3:16", translation: Translations.web),
                       "For God so loved the world…\n— John 3:16 (World English Bible, WEB)")
    }

    func testVerseOfDayRotatesDaily() {
        let cal = Calendar(identifier: .gregorian)
        let d1 = cal.date(from: DateComponents(year: 2026, month: 11, day: 13, hour: 9))!
        let d2 = cal.date(byAdding: .day, value: 1, to: d1)!
        XCTAssertEqual(VerseOfDay.reference(for: d1), VerseOfDay.reference(for: cal.date(byAdding: .hour, value: 10, to: d1)!))
        XCTAssertNotEqual(VerseOfDay.reference(for: d1), VerseOfDay.reference(for: d2))
    }
}

final class BundledBibleTests: XCTestCase {
    private let store = BibleStore.shared

    func testVerseCountAndEveryChapterPresent() {
        XCTAssertEqual(store.verseCount("WEB"), Translations.web.expectedVerses)
        XCTAssertEqual(Books.all.count, 66)
        XCTAssertEqual(Books.all.reduce(0) { $0 + $1.chapters }, 1189)
        for b in Books.all {
            XCTAssertFalse(store.chapter("WEB", book: b.number, chapter: b.chapters).isEmpty, "\(b.name) \(b.chapters)")
        }
    }

    func testKeyVerses() {
        XCTAssertTrue(store.verse("WEB", book: 43, chapter: 3, verse: 16)!.text.hasPrefix("For God so loved the world"))
        XCTAssertTrue(store.verse("WEB", book: 19, chapter: 23, verse: 1)!.text.hasPrefix("Yahweh is my shepherd"))
    }

    func testEveryVerseOfTheDayExists() {
        for r in VerseOfDay.parsed {
            XCTAssertNotNil(store.verse("WEB", book: r.book.number, chapter: r.chapter, verse: r.verse!), r.label())
        }
    }

    func testSearch() {
        let ref = store.search(Translations.web, "Jn 3:16")
        XCTAssertEqual(ref.reference?.label, "John 3:16")
        XCTAssertTrue(ref.verses.isEmpty)
        let phrase = store.search(Translations.web, "born anew")
        XCTAssertTrue(phrase.verses.contains { $0.book == 43 && $0.chapter == 3 && $0.verse == 3 })
        XCTAssertFalse(store.search(Translations.web, "shepherd").verses.isEmpty)
    }
}

@MainActor
final class ReadingPlanTests: XCTestCase {
    func testPlansCoverEveryChapterExactlyOnce() {
        XCTAssertEqual(ReadingPlans.plan("bible-365")!.chapterCount, 1189)
        XCTAssertEqual(ReadingPlans.plan("bible-365")!.dayCount, 365)
        XCTAssertEqual(ReadingPlans.plan("gospels-30")!.chapterCount, 89)
        XCTAssertEqual(ReadingPlans.plan("psalms-30")!.chapterCount, 150)
        XCTAssertEqual(ReadingPlans.plan("nt-90")!.chapterCount, 260)
        for plan in ReadingPlans.all {
            let flat = plan.days.flatMap { $0 }
            XCTAssertEqual(Set(flat).count, flat.count, plan.id)
            XCTAssertFalse(plan.days.contains { $0.isEmpty }, plan.id)
            let sizes = plan.days.map(\.count)
            XCTAssertLessThanOrEqual(sizes.max()! - sizes.min()!, 1, plan.id)
        }
    }

    func testLabels() {
        let g = ReadingPlans.plan("gospels-30")!
        XCTAssertEqual(g.label(day: 1), "Matthew 1–2")
        XCTAssertEqual(ReadingPlans.label([ChapterRef(book: 40, chapter: 28), ChapterRef(book: 41, chapter: 1), ChapterRef(book: 41, chapter: 2)]),
                       "Matthew 28, Mark 1–2")
        XCTAssertEqual(ReadingPlans.plan("proverbs-31")!.label(day: 3), "Proverbs 3")
    }

    func testProgressAndStreak() {
        let store = PlanStore(reset: true)
        let plan = ReadingPlans.plan("psalms-30")!
        let cal = Calendar.current
        let day1 = cal.date(from: DateComponents(year: 2026, month: 12, day: 1, hour: 8))!
        store.start(plan, now: day1)
        XCTAssertEqual(store.activePlan?.id, "psalms-30")
        XCTAssertEqual(store.nextDay(plan), 1)
        store.toggle(plan, day: 1, now: day1)
        store.toggle(plan, day: 2, now: cal.date(byAdding: .day, value: 1, to: day1)!)
        store.toggle(plan, day: 3, now: cal.date(byAdding: .day, value: 2, to: day1)!)
        XCTAssertEqual(store.nextDay(plan), 4)
        XCTAssertEqual(store.streak(now: cal.date(byAdding: .day, value: 2, to: day1)!), 3)
        XCTAssertEqual(store.streak(now: cal.date(byAdding: .day, value: 3, to: day1)!), 3, "streak kept until the day ends")
        XCTAssertEqual(store.streak(now: cal.date(byAdding: .day, value: 5, to: day1)!), 0)
        store.toggle(plan, day: 2)
        XCTAssertEqual(store.nextDay(plan), 2)
        store.stop(plan)
        XCTAssertNil(store.activePlan)
        _ = PlanStore(reset: true)
    }

    func testWidgetLinkOpensVerse() {
        let settings = SettingsStore(reset: true)
        let state = AppState(settings: settings)
        state.handle(URL(string: "bibledaily://read?book=19&chapter=23&verse=1")!)
        XCTAssertEqual(state.book, 19)
        XCTAssertEqual(state.chapter, 23)
        XCTAssertEqual(state.tab, .read)
        state.handle(URL(string: "https://example.com")!)
        XCTAssertEqual(state.book, 19)
    }
}
