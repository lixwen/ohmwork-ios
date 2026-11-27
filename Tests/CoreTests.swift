import XCTest
@testable import Ohmwork

final class CoreTests: XCTestCase {
    func testSIFormatAndParse() {
        XCTAssertEqual(SIFormat.formatSI(0.0047, unit: "A"), "4.7 mA")
        XCTAssertEqual(SIFormat.formatSI(4700, unit: "Ω"), "4.7 kΩ")
        XCTAssertEqual(SIFormat.formatSI(0, unit: "A"), "0 A")
        XCTAssertEqual(SIFormat.sig(4.70, digits: 3), "4.7")
        XCTAssertEqual(SIFormat.fixed(-1.5, decimals: 2), "−1.50")

        XCTAssertEqual(SIFormat.parseSI("4.7k"), 4700, accuracy: 1e-6)
        XCTAssertEqual(SIFormat.parseSI("4k7"), 4700, accuracy: 1e-6)
        XCTAssertEqual(SIFormat.parseSI("100n"), 1e-7, accuracy: 1e-12)
        XCTAssertEqual(SIFormat.parseSI("2.4G"), 2.4e9, accuracy: 1e3)
        XCTAssertEqual(SIFormat.parseSI("20mA"), 0.02, accuracy: 1e-6)
        XCTAssertTrue(SIFormat.parseSI("abc").isNaN)
    }

    func testCircuitMath() {
        XCTAssertEqual(CircuitMath.parallel(100, 100), 50, accuracy: 1e-9)
        XCTAssertEqual(CircuitMath.nearestE(320, series: .e12), 330, accuracy: 1e-6)
        XCTAssertEqual(CircuitMath.nearestE(4600, series: .e24), 4700, accuracy: 1e-6)
        XCTAssertEqual(CircuitMath.ceilE24(305), 330, accuracy: 1e-6)

        let op = CircuitMath.solveDiodeLoop(vs: 5.0, r: 1000.0)
        XCTAssertGreaterThan(op.vd, 0.9)
        XCTAssertLessThan(op.vd, 1.3)
        XCTAssertEqual(op.id, (5.0 - op.vd) / 1000.0, accuracy: 1e-9)
    }

    func testContentRepositoryLoadsAll54LessonsAndFilms() {
        let repo = ContentRepository(bundle: Bundle.main)
        XCTAssertEqual(repo.stages.count, 4)
        XCTAssertEqual(repo.chapters.count, 12)
        XCTAssertEqual(repo.lessons.count, 54)
        XCTAssertEqual(repo.tools.count, 12)
        XCTAssertEqual(repo.glossary.count, 94)

        for ref in repo.lessons {
            let content = repo.loadLessonContent(key: ref.key)
            XCTAssertNotNil(content, "Missing lesson content for \(ref.key)")
            XCTAssertFalse(content?.blocks.isEmpty ?? true, "Empty blocks in \(ref.key)")

            let film = repo.loadFilm(key: ref.key)
            XCTAssertNotNil(film, "Missing film for \(ref.key)")
            XCTAssertGreaterThan(film?.timing.duration ?? 0, 10.0)
        }
    }
}
