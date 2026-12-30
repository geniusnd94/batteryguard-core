import XCTest
@testable import BatteryGuardCore

final class AnalyticsParserTests: XCTestCase {
    func testParseRealisticIPhone12ProMaxNDJSON() throws {
        let ndjson = """
        {"bug_type":"298","timestamp":"2026-12-08 07:15:00.00 +0700","os_version":"iPhone OS 18.1 (22B83)","hardware_model":"iPhone13,4"}
        {"message":{"Count":1,"last_value_NominalChargeCapacity":3245,"last_value_AppleRawMaxCapacity":3280,"last_value_MaximumCapacityPercent":89,"last_value_CycleCount":486,"last_value_MaximumFCC":3695,"last_value_MinimumFCC":3210,"last_value_AverageTemperature":2940,"last_value_MaximumTemperature":37.2,"last_value_MinimumTemperature":218,"last_value_DailyMaxSoc":98,"last_value_DailyMinSoc":24,"last_value_TotalOperatingTime":4820},"name":"com.apple.power.battery.cycle_count"}
        """
        let data = try XCTUnwrap(ndjson.data(using: .utf8))
        let report = try AnalyticsParser.parse(data: data, fileName: "Analytics-2026-12-08.ips.ca.synced")

        XCTAssertEqual(report.deviceIdentifier, "iPhone13,4")
        XCTAssertEqual(report.designCapacitymAh, 3687)
        XCTAssertEqual(report.nominalChargeCapacitymAh, 3245)
        XCTAssertEqual(report.appleRawMaxCapacitymAh, 3280)
        XCTAssertEqual(report.appleReportedMaxPercent, 89)
        XCTAssertEqual(report.cycleCount, 486)
        XCTAssertEqual(report.maximumFCCmAh, 3695)
        XCTAssertEqual(report.minimumFCCmAh, 3210)
        XCTAssertEqual(report.averageTemperatureC ?? 0, 29.4, accuracy: 0.05)
        XCTAssertEqual(report.maximumTemperatureC ?? 0, 37.2, accuracy: 0.05)
        XCTAssertEqual(report.minimumTemperatureC ?? 0, 21.8, accuracy: 0.05)
        XCTAssertEqual(report.dailyMaxSoC, 98)
        XCTAssertEqual(report.dailyMinSoC, 24)
        XCTAssertEqual(report.osVersion, "iPhone OS 18.1 (22B83)")
        XCTAssertEqual(report.actualHealthPercent, (3245.0 / 3687.0) * 100.0, accuracy: 0.01)
        XCTAssertEqual(report.healthGrade, .good)
        XCTAssertFalse(report.isSampleData)
    }

    func testParseMacDiagnosticsPlistWithManufacturerAndSerial() throws {
        let plist: [String: Any] = [
            "ProductType": "iPhone13,4",
            "DesignCapacity": 3687,
            "NominalChargeCapacity": 3390,
            "AppleRawMaxCapacity": 3410,
            "CycleCount": 312,
            "Temperature": 2850,
            "BatterySerialNumber": "F8Y1234567890",
            "Manufacturer": "Desay"
        ]
        let data = try PropertyListSerialization.data(fromPropertyList: plist, format: .xml, options: 0)
        let report = try AnalyticsParser.parse(data: data, fileName: "battery-diag.plist")

        XCTAssertEqual(report.designCapacitymAh, 3687)
        XCTAssertEqual(report.nominalChargeCapacitymAh, 3390)
        XCTAssertEqual(report.cycleCount, 312)
        XCTAssertEqual(report.averageTemperatureC ?? 0, 28.5, accuracy: 0.05)
        XCTAssertEqual(report.manufacturerResult.manufacturer, .desay)
        XCTAssertEqual(report.manufacturerResult.serialNumber, "F8Y1234567890")
        XCTAssertEqual(report.manufacturerResult.source, .diagnosticsExport)
    }

    func testEmptyAndMissingMetricsThrowTypedErrors() {
        XCTAssertThrowsError(try AnalyticsParser.parse(data: Data())) { error in
            XCTAssertEqual(error as? AnalyticsParserError, .emptyData)
        }

        let unrelated = Data(#"{"hello":"world"}"#.utf8)
        XCTAssertThrowsError(try AnalyticsParser.parse(data: unrelated)) { error in
            XCTAssertEqual(error as? AnalyticsParserError, .noBatteryMetricsFound)
        }
    }
}
