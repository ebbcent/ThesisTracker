import XCTest
@testable import Writing_Process

/// 5.40 — corrections issues de l'audit : chiffres d'écriture, imports, objectifs,
/// projections, mode mots, synchronisation entre les deux Mac.
@MainActor
final class Audit540Tests: XCTestCase {

    private var store: DataStore { DataStore.preview }

    private func prepare() -> () -> Void {
        let saved = store.data
        store.data.projects = []
        store.data.restDays = []
        store.data.writingSchedule = nil
        store.data.useWordCount = false
        store.dataVersion += 1
        return { [store] in
            store.data = saved
            store.dataVersion += 1
        }
    }

    private func date(_ s: String) -> Date { DataStore.parseDate(s)! }

    // MARK: Chiffres d'écriture

    func testCorrectionOnOneChapterDoesNotEraseWritingOnAnother() {
        let restore = prepare(); defer { restore() }
        var ch3 = Chapter(name: "Ch 3", goal: 50_000)
        var correction = DailyEntry(date: "2026-10-20", totalCount: 37_000)
        correction.isCorrection = true
        ch3.entries = [DailyEntry(date: "2026-10-19", totalCount: 40_000), correction]
        var ch4 = Chapter(name: "Ch 4", goal: 50_000)
        ch4.entries = [DailyEntry(date: "2026-10-19", totalCount: 10_000),
                       DailyEntry(date: "2026-10-20", totalCount: 13_000)]
        var project = Project(name: "Thèse")
        project.chapters = [ch3, ch4]
        store.data.projects = [project]
        store.dataVersion += 1

        XCTAssertEqual(store.writtenIncrements { _, _ in true }["2026-10-20"], 3_000)
        XCTAssertEqual(AchievementCatalog.writtenTotals(store: store)["2026-10-20"], 3_000)
    }

    func testImportIsNotWriting() {
        let restore = prepare(); defer { restore() }
        var ch = Chapter(name: "Ch", goal: 200_000)
        var imported = DailyEntry(date: "2026-10-20", totalCount: 90_000)
        imported.isImport = true
        ch.entries = [DailyEntry(date: "2026-10-19", totalCount: 10_000), imported]
        var project = Project(name: "Thèse")
        project.chapters = [ch]
        store.data.projects = [project]
        store.dataVersion += 1

        XCTAssertNil(store.writtenTotals()["2026-10-20"])
        XCTAssertEqual(store.dailyTotals()["2026-10-20"], 80_000, "le cumul garde le texte importé")
    }

    // MARK: Fusion entre les deux Mac

    func testNormalizeKeepsFlagsOfTheOtherCopy() {
        var low = DailyEntry(date: "2026-10-20", totalCount: 1_000)
        low.isImport = true
        let high = DailyEntry(date: "2026-10-20", totalCount: 2_000)
        var ch = Chapter(name: "Ch", goal: 10_000)
        ch.entries = [low, high]
        var project = Project(name: "Thèse")
        project.chapters = [ch]
        var data = AppData()
        data.projects = [project]

        DataSync.normalize(&data)

        let kept = data.projects[0].chapters[0].entries
        XCTAssertEqual(kept.count, 1)
        XCTAssertEqual(kept.first?.totalCount, 2_000)
        XCTAssertEqual(kept.first?.isImport, true)
    }

    func testOldChallengeDecodesWithoutAdjustmentMark() throws {
        let json = #"{"id":"3F2504E0-4F89-11D3-9A0C-0305E82C3301","weekKey":"2026-W43","kind":"streak","target":5}"#.data(using: .utf8)!
        let challenge = try JSONDecoder().decode(WeeklyChallenge.self, from: json)
        XCTAssertNil(challenge.targetAdjusted)
    }

    func testWeeklyPomodoroGoalIsSharedOnce() throws {
        let restore = prepare(); defer { restore() }
        let suite = "Audit540Tests-\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }

        defaults.set(8, forKey: "weeklyPomodoroGoal")
        store.migrateLocalGoalSettingsIfNeeded(defaults: defaults)
        XCTAssertEqual(store.data.writingSchedule?.weeklyPomodoroGoal, 8)

        // La valeur partagée l'emporte ensuite sur la copie locale.
        defaults.set(3, forKey: "weeklyPomodoroGoal")
        store.migrateLocalGoalSettingsIfNeeded(defaults: defaults)
        XCTAssertEqual(defaults.integer(forKey: "weeklyPomodoroGoal"), 8)
    }

    // MARK: Objectif du jour

    func testDailyGoalForADate() {
        let restore = prepare(); defer { restore() }
        store.data.dailyGoal = 1_500
        XCTAssertEqual(store.dailyGoal(for: date("2026-10-21")), 1_500)

        store.data.restDays = ["2026-10-21"]
        XCTAssertEqual(store.dailyGoal(for: date("2026-10-21")), 0, "jour de repos : pas d'objectif")

        store.data.restDays = []
        var schedule = WritingSchedule()
        schedule.workWeekdays = [2, 3, 4, 5, 6]
        store.data.writingSchedule = schedule
        XCTAssertEqual(store.dailyGoal(for: date("2026-10-25")), 0, "dimanche non prévu")
        XCTAssertEqual(store.dailyGoal(forDateString: "2026-10-21"), 1_500)
    }

    // MARK: Projection

    func testRemainingExcludesArchivedProjects() {
        let restore = prepare(); defer { restore() }
        var ch = Chapter(name: "Ch", goal: 30_000)
        ch.entries = [DailyEntry(date: "2026-10-01", totalCount: 10_000)]
        var active = Project(name: "Thèse")
        active.chapters = [ch]
        var old = Project(name: "Ancien")
        old.chapters = [Chapter(name: "Vieux", goal: 50_000)]
        old.isArchived = true
        store.data.projects = [active, old]
        store.dataVersion += 1

        XCTAssertEqual(store.thesisRemainingChars, 20_000)
        XCTAssertEqual(store.thesisRemainingChars, store.thesisRemaining)
    }

    func testNoProjectionWithoutRecentWriting() {
        let restore = prepare(); defer { restore() }
        var ch = Chapter(name: "Ch", goal: 30_000)
        ch.entries = [DailyEntry(date: "2020-01-01", totalCount: 10_000)]
        var project = Project(name: "Thèse")
        project.chapters = [ch]
        store.data.projects = [project]
        store.dataVersion += 1

        XCTAssertNil(store.thesisProjectedDays)
    }

    // MARK: Mode mots

    func testWordModeConversion() {
        let restore = prepare(); defer { restore() }
        XCTAssertEqual(store.charsFromInput(2_000), 2_000)
        store.data.useWordCount = true
        XCTAssertEqual(store.charsFromInput(2_000), 10_000)
        XCTAssertEqual(store.inputFromChars(10_000), 2_000)
    }
}
