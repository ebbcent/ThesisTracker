import XCTest
@testable import Writing_Process

/// 5.39 — saisie d'un total pour une date passée depuis l'accueil Tuiles.
@MainActor
final class PastDateEntryTests: XCTestCase {

    private var store: DataStore { DataStore.preview }

    private func day(_ offset: Int) -> String {
        let date = Calendar(identifier: .gregorian).date(byAdding: .day, value: -offset, to: Date())!
        return DataStore.dateString(from: date)
    }

    func testPastEntryBetweenTwoDaysSplitsTheIncrement() {
        let saved = store.data.projects
        defer { store.data.projects = saved; store.dataVersion += 1 }

        var chapter = Chapter(name: "Ch", goal: 10_000)
        chapter.entries = [DailyEntry(date: day(3), totalCount: 1_000),
                           DailyEntry(date: day(1), totalCount: 3_000)]
        var project = Project(name: "Thèse")
        project.chapters = [chapter]
        store.data.projects = [project]

        store.setTotalForDate(2_000, for: chapter.id, in: project.id, date: day(2))

        let updated = store.data.projects[0].chapters[0]
        XCTAssertEqual(updated.entryForDate(day(2))?.totalCount, 2_000)
        XCTAssertEqual(updated.increment(for: day(2)), 1_000)
        XCTAssertEqual(updated.increment(for: day(1)), 1_000)
        XCTAssertNil(updated.entryForDate(day(0)), "la saisie passée ne crée rien aujourd'hui")
    }

    func testPastEntryOnEmptyDayCountsForThatDay() {
        let saved = store.data.projects
        defer { store.data.projects = saved; store.dataVersion += 1 }

        var chapter = Chapter(name: "Ch", goal: 10_000)
        chapter.entries = [DailyEntry(date: day(5), totalCount: 4_000)]
        var project = Project(name: "Thèse")
        project.chapters = [chapter]
        store.data.projects = [project]

        store.setTotalForDate(4_800, for: chapter.id, in: project.id, date: day(4))

        XCTAssertEqual(store.data.projects[0].chapters[0].increment(for: day(4)), 800)
    }
}
