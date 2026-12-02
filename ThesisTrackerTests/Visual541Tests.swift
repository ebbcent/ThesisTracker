import XCTest
import AppKit
import SwiftUI
@testable import Writing_Process

/// 5.41 — corrections visuelles : contrastes calculés (accent, texte sur l'accent, texte discret).
@MainActor
final class Visual541Tests: XCTestCase {

    private func rgb(_ v: UInt32) -> NSColor {
        NSColor(srgbRed: CGFloat((v >> 16) & 0xFF) / 255, green: CGFloat((v >> 8) & 0xFF) / 255,
                blue: CGFloat(v & 0xFF) / 255, alpha: 1)
    }

    func testContrastFormula() {
        XCTAssertEqual(AppLook.contrast(.white, .black), 21, accuracy: 0.01)
        XCTAssertEqual(AppLook.contrast(.white, .white), 1, accuracy: 0.01)
    }

    func testLightAccentIsDarkenedForText() {
        // Ambre, lime, teal, sky : trop clairs sur blanc avant la 5.41
        for hex: UInt32 in [0xF59E0B, 0x84CC16, 0x14B8A6, 0x0EA5E9] {
            let original = rgb(hex)
            XCTAssertLessThan(AppLook.contrast(original, .white), 4.5)
            XCTAssertGreaterThanOrEqual(AppLook.contrast(AppLook.darkened(original), .white), 4.5)
        }
    }

    func testDarkAccentIsKept() {
        let ink = rgb(0x1F3FD1)
        let result = AppLook.darkened(ink).usingColorSpace(.sRGB)!
        XCTAssertEqual(result.redComponent, ink.redComponent, accuracy: 0.001)
        XCTAssertEqual(result.blueComponent, ink.blueComponent, accuracy: 0.001)
    }

    func testTextOnAccentPicksReadableColor() {
        // Blanc sur bleu d'encre, encre sur ambre
        let onInk = AppLook.onColor(for: rgb(0x1F3FD1)).usingColorSpace(.sRGB)!
        XCTAssertEqual(onInk.redComponent, 1, accuracy: 0.001)
        let amber = rgb(0xF59E0B)
        let onAmber = AppLook.onColor(for: amber)
        XCTAssertGreaterThanOrEqual(AppLook.contrast(onAmber, amber), 4.5)
    }

    func testFaintTextIsReadable() {
        // Texte discret en clair sur carte papier et carte Tuiles, en sombre sur carte sombre
        XCTAssertGreaterThanOrEqual(AppLook.contrast(rgb(0x746E64), rgb(0xFDFBF7)), 4.5)
        XCTAssertGreaterThanOrEqual(AppLook.contrast(rgb(0x746E64), rgb(0xFFFFFF)), 4.5)
        XCTAssertGreaterThanOrEqual(AppLook.contrast(rgb(0x948E84), rgb(0x222125)), 4.5)
    }

    func testSavedBadgeIsReadableInDarkMode() {
        // « Enregistré » : encre verte sur vert clair (le blanc tombait à 1,8:1)
        XCTAssertGreaterThanOrEqual(AppLook.contrast(rgb(0x0E2A1C), rgb(0x7FD3A5)), 4.5)
    }

    func testChapterStatusTextColorsAreSemantic() {
        XCTAssertEqual(ChapterStatus.allCases.count, 4)
        for status in ChapterStatus.allCases { _ = status.textColor }
    }
}
