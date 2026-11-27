import XCTest
@testable import Ohmwork

final class IntegrityTests: XCTestCase {
    func testWidgetRegistryCoversAll96LessonAndAppWidgets() {
        let repo = ContentRepository(bundle: Bundle.main)
        var referenced = repo.allReferencedWidgetNames()
        // HomePage and ToolsPage also instantiate these directly
        referenced.insert("OhmsLawLab")
        referenced.insert("ColorCodeLab")

        XCTAssertEqual(referenced.count, 96, "Expected 96 unique widgets across all 54 lessons + Home + Tools")
        let missing = referenced.subtracting(WidgetRegistry.supportedWidgetNames)
        XCTAssertTrue(missing.isEmpty, "Missing widgets in WidgetRegistry: \(missing.sorted())")
    }

    func testGlossaryLessonsExistAndFilmsComplete() {
        let repo = ContentRepository(bundle: Bundle.main)
        for entry in repo.glossary {
            if let key = entry.lesson {
                XCTAssertNotNil(repo.findLesson(key), "Glossary term '\(entry.term)' points to unknown lesson '\(key)'")
            }
        }
        for ref in repo.lessons {
            let film = repo.loadFilm(key: ref.key)
            XCTAssertNotNil(film, "Missing film for \(ref.key)")
            if let film {
                XCTAssertFalse(film.timing.lines.isEmpty, "Film timing lines empty for \(ref.key)")
                XCTAssertTrue(FileManager.default.fileExists(atPath: film.audioURL.path), "Missing audio.mp3 for \(ref.key)")
            }
        }
    }

    func testAll11ToolCalculators() throws {
        // 1. ohm (求电流: 5V / 1k -> 5 mA, 25 mW)
        let ohm = try XCTUnwrap(ToolCalculators.definitions["ohm"])
        if case .success(let res) = ohm.variants[0].compute(["v": 5, "r": 1000]) {
            XCTAssertEqual(res[0].value, "5 mA")
            XCTAssertEqual(res[1].value, "25 mW")
        } else { XCTFail("ohm failed") }

        // 2. led (5V, Vf=2V, I=10mA -> exact 300Ω, E24 300Ω, 10 mA)
        let led = try XCTUnwrap(ToolCalculators.definitions["led"])
        if case .success(let res) = led.variants[0].compute(["vs": 5, "vf": 2.0, "i": 0.01]) {
            XCTAssertEqual(res[0].value, "300 Ω")
            XCTAssertEqual(res[1].value, "300 Ω")
        } else { XCTFail("led failed") }
        if case .success = led.variants[0].compute(["vs": 1.8, "vf": 2.0, "i": 0.01]) {
            XCTFail("led should fail when vs <= vf")
        }

        // 3. divider (12V, 30k, 10k -> 3 V, 300 μA, 7.5 kΩ)
        let div = try XCTUnwrap(ToolCalculators.definitions["divider"])
        if case .success(let res) = div.variants[0].compute(["vin": 12, "r1": 30000, "r2": 10000]) {
            XCTAssertEqual(res[0].value, "3 V")
            XCTAssertEqual(res[1].value, "300 μA")
            XCTAssertEqual(res[2].value, "7.5 kΩ")
        } else { XCTFail("divider failed") }

        // 4. rc (10k, 100n -> τ = 1 ms, 5τ = 5 ms, fc = 159 Hz)
        let rc = try XCTUnwrap(ToolCalculators.definitions["rc"])
        if case .success(let res) = rc.variants[0].compute(["r": 10000, "c": 1e-7]) {
            XCTAssertEqual(res[0].value, "1 ms")
            XCTAssertEqual(res[1].value, "5 ms")
            XCTAssertEqual(res[2].value, "159 Hz")
        } else { XCTFail("rc failed") }

        // 5. lc (10u, 100p -> f0 ≈ 5.03 MHz, Z0 ≈ 316 Ω)
        let lc = try XCTUnwrap(ToolCalculators.definitions["lc"])
        if case .success(let res) = lc.variants[0].compute(["l": 10e-6, "c": 100e-12]) {
            XCTAssertEqual(res[0].value, "5.03 MHz")
            XCTAssertEqual(res[1].value, "316 Ω")
        } else { XCTFail("lc failed") }

        // 6. series-parallel (10k, 4.7k -> 14.7 kΩ, 3.2 kΩ)
        let sp = try XCTUnwrap(ToolCalculators.definitions["series-parallel"])
        if case .success(let res) = sp.variants[0].compute(["r1": 10000, "r2": 4700]) {
            XCTAssertEqual(res[0].value, "14.7 kΩ")
            XCTAssertEqual(res[1].value, "3.2 kΩ")
        } else { XCTFail("series-parallel failed") }

        // 7. battery (2000 mAh, 20 mA -> 100 小时 -> 4.17 天, 80% -> 3.33 天)
        let bat = try XCTUnwrap(ToolCalculators.definitions["battery"])
        if case .success(let res) = bat.variants[0].compute(["cap": 2000, "i": 0.02]) {
            XCTAssertTrue(res[0].value.contains("天"))
            XCTAssertTrue(res[1].value.contains("天"))
        } else { XCTFail("battery failed") }

        // 8. decibel (10 -> 20.00 dB, 10.00 dB; 20 dBm -> 100 mW)
        let db = try XCTUnwrap(ToolCalculators.definitions["decibel"])
        if case .success(let res) = db.variants[0].compute(["x": 10]) {
            XCTAssertEqual(res[0].value, "20.00 dB")
            XCTAssertEqual(res[1].value, "10.00 dB")
        } else { XCTFail("decibel ratio failed") }
        if case .success(let res) = db.variants[2].compute(["dbm": 20]) {
            XCTAssertEqual(res[0].value, "100 mW")
        } else { XCTFail("decibel dbm failed") }

        // 9. wavelength (2.4 GHz -> 125 mm)
        let wave = try XCTUnwrap(ToolCalculators.definitions["wavelength"])
        if case .success(let res) = wave.variants[0].compute(["f": 2.4e9]) {
            XCTAssertEqual(res[0].value, "125 mm")
        } else { XCTFail("wavelength failed") }

        // 10. adc (3.3 V, 12 bits -> 4,096 steps, 806 μV)
        let adc = try XCTUnwrap(ToolCalculators.definitions["adc"])
        if case .success(let res) = adc.variants[0].compute(["vref": 3.3, "bits": 12]) {
            XCTAssertEqual(res[1].value, "806 μV")
        } else { XCTFail("adc failed") }

        // 11. 555 (10k, 47k, 10u -> ~1.39 Hz)
        let t555 = try XCTUnwrap(ToolCalculators.definitions["555"])
        if case .success(let res) = t555.variants[0].compute(["ra": 10000, "rb": 47000, "c": 10e-6]) {
            XCTAssertEqual(res[0].value, "1.39 Hz")
            XCTAssertEqual(res[3].value, "54.8%")
        } else { XCTFail("555 failed") }
    }
}
