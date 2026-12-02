import XCTest
@testable import Writing_Process

/// Réglages › Raccourcis : lettres ⇧⌘ et ⌃⌥ déjà prises refusées.
@MainActor
final class ShortcutConflictTests: XCTestCase {
    private func shiftCommand(_ key: String, other: String = "t") -> String? {
        SettingsView.shiftCommandConflict(key, defaultKey: "i", otherKey: other, otherDefault: "t",
                                          otherLabel: "Sprint d'écriture")
    }

    func testReservedShiftCommandLettersAreRefused() {
        for letter in ["f", "p", "j", "d", "z", "e", "h", "b"] {
            XCTAssertNotNil(shiftCommand(letter), "⇧⌘\(letter.uppercased()) devrait être refusé")
            XCTAssertNotNil(shiftCommand(letter.uppercased()))
        }
    }

    func testFreeLettersAreAccepted() {
        XCTAssertNil(shiftCommand("i"))
        XCTAssertNil(shiftCommand("w"))
        XCTAssertNil(shiftCommand("k"))   // ⌥⇧⌘K (Sanctuaire) ne bloque pas ⇧⌘K
        XCTAssertNil(shiftCommand(""))    // vide = lettre par défaut « i »
    }

    func testBothCustomLettersMustDiffer() {
        XCTAssertNotNil(shiftCommand("t"))              // même lettre que le sprint
        XCTAssertNotNil(shiftCommand("w", other: "w"))
        XCTAssertNotNil(shiftCommand("", other: "i"))   // vide = « i », déjà pris par l'autre
        XCTAssertNil(shiftCommand("t", other: "w"))
        XCTAssertNotNil(shiftCommand("t", other: ""))   // l'autre vide = « t » par défaut
    }

    func testControlOptionLetters() {
        XCTAssertNotNil(SettingsView.controlOptionConflict("p"))
        XCTAssertNotNil(SettingsView.controlOptionConflict("N"))
        XCTAssertNil(SettingsView.controlOptionConflict("f"))
        XCTAssertNil(SettingsView.controlOptionConflict(""))
    }
}
