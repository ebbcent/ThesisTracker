import XCTest
import Foundation
@testable import Writing_Process

/// Activité : les chiffres de la carte portent sur les 365 jours affichés.
@MainActor
final class HeatmapWindowTests: XCTestCase {
    private var cal: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.firstWeekday = 2
        return c
    }

    private func date(_ s: String) -> Date {
        guard let d = DataStore.parseDate(s) else {
            XCTFail("Date invalide : \(s)")
            return Date()
        }
        return d
    }

    func testKeepsExactly365DaysEndingToday() {
        let totals: [String: Int] = [
            "2024-12-31": 900,   // plus d'un an avant : exclu
            "2025-06-15": 500,   // aujourd'hui − 365 : exclu
            "2025-06-16": 300,   // aujourd'hui − 364 : premier jour de la carte
            "2026-01-10": 200,
            "2026-06-15": 100,   // aujourd'hui
            "2026-06-16": 50     // demain : exclu
        ]
        let window = HeatmapView.totalsInWindow(totals, endingOn: date("2026-06-15"), calendar: cal)
        XCTAssertEqual(Set(window.keys), ["2025-06-16", "2026-01-10", "2026-06-15"])
        XCTAssertEqual(window.values.reduce(0, +), 600)
    }

    func testEmptyAndCustomLength() {
        XCTAssertTrue(HeatmapView.totalsInWindow([:], endingOn: date("2026-06-15"), calendar: cal).isEmpty)
        let totals = ["2026-06-13": 1, "2026-06-14": 2, "2026-06-15": 3]
        let window = HeatmapView.totalsInWindow(totals, endingOn: date("2026-06-15"), days: 2, calendar: cal)
        XCTAssertEqual(window, ["2026-06-14": 2, "2026-06-15": 3])
        XCTAssertTrue(HeatmapView.totalsInWindow(totals, endingOn: date("2026-06-15"), days: 0, calendar: cal).isEmpty)
    }

    func testLeapYearWindow() {
        // 2024 est bissextile : la fenêtre se terminant le 2024-12-31 commence le 2024-01-02.
        let totals = ["2024-01-01": 10, "2024-01-02": 20, "2024-02-29": 30]
        let window = HeatmapView.totalsInWindow(totals, endingOn: date("2024-12-31"), calendar: cal)
        XCTAssertEqual(window, ["2024-01-02": 20, "2024-02-29": 30])
    }
}
