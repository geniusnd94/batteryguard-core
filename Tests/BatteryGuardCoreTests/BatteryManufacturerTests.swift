import XCTest
@testable import BatteryGuardCore

final class BatteryManufacturerTests: XCTestCase {
    func testSerialPrefixDecoding() {
        let desay = BatteryManufacturerDecoder.decode(
            manufacturerName: nil,
            serialNumber: "F8Y0412345678",
            source: .manualSerial
        )
        XCTAssertEqual(desay.manufacturer, .desay)
        XCTAssertEqual(desay.source, .manualSerial)

        let sunwoda = BatteryManufacturerDecoder.decode(
            manufacturerName: nil,
            serialNumber: "f5d9988776655",
            source: .manualSerial
        )
        XCTAssertEqual(sunwoda.manufacturer, .sunwoda)

        let simplo = BatteryManufacturerDecoder.decode(
            manufacturerName: nil,
            serialNumber: "SMP44556677",
            source: .manualSerial
        )
        XCTAssertEqual(simplo.manufacturer, .simplo)
    }

    func testManufacturerStringMatching() {
        let atl = BatteryManufacturerDecoder.decode(
            manufacturerName: "Amperex Technology Limited",
            serialNumber: nil,
            source: .diagnosticsExport
        )
        XCTAssertEqual(atl.manufacturer, .atl)

        let lg = BatteryManufacturerDecoder.decode(
            manufacturerName: "LG Chem",
            serialNumber: nil,
            source: .diagnosticsExport
        )
        XCTAssertEqual(lg.manufacturer, .lgChem)
    }

    func testUnavailableFallbackWhenNoDataProvided() {
        let result = BatteryManufacturerDecoder.decode(
            manufacturerName: "   ",
            serialNumber: "",
            source: .analyticsFile
        )
        XCTAssertEqual(result.manufacturer, .unavailableOnStandardIOS)
        XCTAssertEqual(result.source, .unavailable)
    }
}
