import XCTest
@testable import Writing_Process

/// Carnet de fragments : lecture des tags saisis dans la feuille de modification.
@MainActor
final class FragmentEditTests: XCTestCase {
    func testParseTags() {
        XCTAssertEqual(EditFragmentSheet.parseTags("thèse, #archives,  Rex , thèse"), ["thèse", "archives", "Rex"])
        XCTAssertEqual(EditFragmentSheet.parseTags(""), [])
        XCTAssertEqual(EditFragmentSheet.parseTags(" , ,# , "), [])
        XCTAssertEqual(EditFragmentSheet.parseTags("Citation, citation"), ["Citation"])
        XCTAssertEqual(EditFragmentSheet.parseTags("##double"), ["double"])
    }
}
