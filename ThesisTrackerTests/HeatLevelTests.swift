import XCTest
@testable import Writing_Process

/// 5.41 — échelle de couleur d'Activité et du Calendrier : paliers relatifs à l'objectif du jour
/// (écrit, 25 %, 50 %, 100 %) au lieu des seuils fixes 400 / 1 200 / 2 500 signes.
@MainActor
final class HeatLevelTests: XCTestCase {

    private var store: DataStore { DataStore.preview }

    func testNothingWrittenIsLevelZero() {
        XCTAssertEqual(HeatmapView.heatLevel(count: 0, goal: 1_000), 0)
        XCTAssertEqual(HeatmapView.heatLevel(count: -50, goal: 1_000), 0)
        XCTAssertEqual(HeatmapView.heatLevel(count: 0, goal: 0), 0)
    }

    func testLevelsFollowGoalShare() {
        let goal: Int = 2_000
        XCTAssertEqual(HeatmapView.heatLevel(count: 1, goal: goal), 1)
        XCTAssertEqual(HeatmapView.heatLevel(count: 499, goal: goal), 1)
        XCTAssertEqual(HeatmapView.heatLevel(count: 500, goal: goal), 2)    // 25 %
        XCTAssertEqual(HeatmapView.heatLevel(count: 999, goal: goal), 2)
        XCTAssertEqual(HeatmapView.heatLevel(count: 1_000, goal: goal), 3)  // 50 %
        XCTAssertEqual(HeatmapView.heatLevel(count: 1_999, goal: goal), 3)
        XCTAssertEqual(HeatmapView.heatLevel(count: 2_000, goal: goal), 4)  // 100 %
        XCTAssertEqual(HeatmapView.heatLevel(count: 9_000, goal: goal), 4)
    }

    func testSameCountDependsOnGoal() {
        // 1 000 signes : objectif atteint pour un petit objectif, simple quart pour un gros.
        XCTAssertEqual(HeatmapView.heatLevel(count: 1_000, goal: 800), 4)
        XCTAssertEqual(HeatmapView.heatLevel(count: 1_000, goal: 4_000), 2)
    }

    func testWithoutGoalAnyWritingIsAtLeastLevelOne() {
        XCTAssertEqual(HeatmapView.heatLevel(count: 1, goal: 0), 1)
        XCTAssertEqual(HeatmapView.heatLevel(count: 50_000, goal: 0), 1)
    }

    func testRestDayFallsBackToUsualGoal() {
        let saved = store.data
        defer {
            store.data = saved
            store.dataVersion += 1
        }
        store.data.writingSchedule = nil
        store.data.dailyGoal = 1_200
        store.data.restDays = ["2026-10-20"]
        store.dataVersion += 1

        XCTAssertEqual(store.dailyGoal(forDateString: "2026-10-20"), 0)
        XCTAssertEqual(HeatmapView.scaleGoal(store: store, dateString: "2026-10-20"), 1_200)
        XCTAssertEqual(HeatmapView.heatLevel(count: 1_200,
                                             goal: HeatmapView.scaleGoal(store: store, dateString: "2026-10-20")), 4)
    }
}
