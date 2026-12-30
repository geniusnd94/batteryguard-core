import BatteryGuardCore
import Foundation

struct AssertionFailure: Error, CustomStringConvertible {
    let description: String
}

func assertTrue(_ condition: Bool, _ message: String) throws {
    if !condition {
        throw AssertionFailure(description: message)
    }
}

func assertEqual<T: Equatable>(_ lhs: T, _ rhs: T, _ message: String) throws {
    if lhs != rhs {
        throw AssertionFailure(description: "\(message) (got \(lhs), expected \(rhs))")
    }
}

func assertClose(_ lhs: Double, _ rhs: Double, accuracy: Double, _ message: String) throws {
    if abs(lhs - rhs) > accuracy {
        throw AssertionFailure(description: "\(message) (got \(lhs), expected \(rhs) ± \(accuracy))")
    }
}

func testAnalyticsParser() throws {
    let ndjson = """
    {"bug_type":"298","timestamp":"2026-12-08 07:15:00.00 +0700","os_version":"iPhone OS 18.1 (22B83)","hardware_model":"iPhone13,4"}
    {"message":{"Count":1,"last_value_NominalChargeCapacity":3245,"last_value_AppleRawMaxCapacity":3280,"last_value_MaximumCapacityPercent":89,"last_value_CycleCount":486,"last_value_MaximumFCC":3695,"last_value_MinimumFCC":3210,"last_value_AverageTemperature":2940,"last_value_MaximumTemperature":37.2,"last_value_MinimumTemperature":218,"last_value_DailyMaxSoc":98,"last_value_DailyMinSoc":24,"last_value_TotalOperatingTime":4820},"name":"com.apple.power.battery.cycle_count"}
    """
    let report = try AnalyticsParser.parse(
        data: Data(ndjson.utf8),
        fileName: "Analytics-2026-12-08.ips.ca.synced"
    )
    try assertEqual(report.deviceIdentifier, "iPhone13,4", "NDJSON deviceIdentifier")
    try assertEqual(report.designCapacitymAh, 3687, "NDJSON designCapacitymAh")
    try assertEqual(report.nominalChargeCapacitymAh, 3245, "NDJSON nominalChargeCapacitymAh")
    try assertEqual(report.appleRawMaxCapacitymAh, 3280, "NDJSON appleRawMaxCapacitymAh")
    try assertEqual(report.appleReportedMaxPercent, 89, "NDJSON appleReportedMaxPercent")
    try assertEqual(report.cycleCount, 486, "NDJSON cycleCount")
    try assertClose(report.averageTemperatureC ?? 0, 29.4, accuracy: 0.05, "NDJSON avg temp")
    try assertClose(report.maximumTemperatureC ?? 0, 37.2, accuracy: 0.05, "NDJSON max temp")
    try assertClose(report.minimumTemperatureC ?? 0, 21.8, accuracy: 0.05, "NDJSON min temp")
    try assertEqual(report.healthGrade, .good, "NDJSON healthGrade")
    try assertTrue(!report.isSampleData, "NDJSON not sample data")

    // Plist diagnostics export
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
    let plistData = try PropertyListSerialization.data(fromPropertyList: plist, format: .xml, options: 0)
    let plistReport = try AnalyticsParser.parse(data: plistData, fileName: "diag.plist")
    try assertEqual(plistReport.manufacturerResult.manufacturer, .desay, "Plist manufacturer")
    try assertEqual(plistReport.manufacturerResult.serialNumber, "F8Y1234567890", "Plist serial")
    try assertEqual(plistReport.manufacturerResult.source, .diagnosticsExport, "Plist source")

    // Malformed line regex fallback
    let malformed = """
    not valid json { "last_value_NominalChargeCapacity": 3180, "last_value_CycleCount": 510, "last_value_AverageTemperature": 302 }
    """
    let regexReport = try AnalyticsParser.parse(data: Data(malformed.utf8))
    try assertEqual(regexReport.nominalChargeCapacitymAh, 3180, "Regex fallback capacity")
    try assertEqual(regexReport.cycleCount, 510, "Regex fallback cycleCount")

    // Empty & no-metrics errors
    do {
        _ = try AnalyticsParser.parse(data: Data())
        throw AssertionFailure(description: "Expected emptyData error")
    } catch let err as AnalyticsParserError {
        try assertEqual(err, .emptyData, "Empty data error")
    }

    do {
        _ = try AnalyticsParser.parse(data: Data(#"{"hello":"world"}"#.utf8))
        throw AssertionFailure(description: "Expected noBatteryMetricsFound error")
    } catch let err as AnalyticsParserError {
        try assertEqual(err, .noBatteryMetricsFound, "No metrics error")
    }
}

func testBatteryManufacturer() throws {
    let desay = BatteryManufacturerDecoder.decode(
        manufacturerName: nil,
        serialNumber: "F8Y0412345678",
        source: .manualSerial
    )
    try assertEqual(desay.manufacturer, .desay, "Serial F8Y -> Desay")

    let sunwoda = BatteryManufacturerDecoder.decode(
        manufacturerName: nil,
        serialNumber: "f5d9988776655",
        source: .manualSerial
    )
    try assertEqual(sunwoda.manufacturer, .sunwoda, "Serial f5d -> Sunwoda")

    let simplo = BatteryManufacturerDecoder.decode(
        manufacturerName: nil,
        serialNumber: "SMP44556677",
        source: .manualSerial
    )
    try assertEqual(simplo.manufacturer, .simplo, "Serial SMP -> Simplo")

    let atl = BatteryManufacturerDecoder.decode(
        manufacturerName: "Amperex Technology Limited",
        serialNumber: nil,
        source: .diagnosticsExport
    )
    try assertEqual(atl.manufacturer, .atl, "Vendor ATL")

    let unavailable = BatteryManufacturerDecoder.decode(
        manufacturerName: " ",
        serialNumber: "",
        source: .analyticsFile
    )
    try assertEqual(unavailable.manufacturer, .unavailableOnStandardIOS, "Unavailable fallback")
}

func testBatteryUsageStore() throws {
    let tempDir = FileManager.default.temporaryDirectory
        .appendingPathComponent("SelfTest-Usage-\(UUID().uuidString)")
    let fileURL = tempDir.appendingPathComponent("usage.json")
    defer { try? FileManager.default.removeItem(at: tempDir) }

    let now = Date()
    let store = BatteryUsageStore(storageURL: fileURL)
    store.recordBatch([
        BatterySample(timestamp: now.addingTimeInterval(-6 * 3600), levelPercent: 40, state: .charging),
        BatterySample(timestamp: now.addingTimeInterval(-5 * 3600), levelPercent: 80, state: .charging),
        BatterySample(timestamp: now.addingTimeInterval(-4 * 3600), levelPercent: 100, state: .full),
        BatterySample(timestamp: now.addingTimeInterval(-3 * 3600), levelPercent: 95, state: .unplugged),
        BatterySample(timestamp: now.addingTimeInterval(-2 * 3600), levelPercent: 85, state: .unplugged),
        BatterySample(timestamp: now.addingTimeInterval(-1 * 3600), levelPercent: 75, state: .unplugged),
        BatterySample(timestamp: now, levelPercent: 65, state: .unplugged)
    ])

    let reloaded = BatteryUsageStore(storageURL: fileURL)
    try assertEqual(reloaded.allSamples().count, 7, "Persisted sample count")
    let summary = reloaded.summary(referenceDate: now)
    try assertEqual(summary.sessions.count, 1, "Charging session count")
    try assertClose(summary.averageDrainPercentPerHour ?? 0, 10.0, accuracy: 0.05, "Drain rate %/hr")
    try assertClose(summary.averageChargePercentPerHour ?? 0, 30.0, accuracy: 0.05, "Charge rate %/hr")
    try assertClose(summary.estimatedTimeRemainingSeconds ?? 0, 23_400, accuracy: 10, "ETA remaining")
    try assertClose(summary.timeSinceLastUnplugSeconds ?? 0, 3 * 3600, accuracy: 5, "Time since unplug")
}

do {
    try testAnalyticsParser()
    print("[PASS] AnalyticsParser")
    try testBatteryManufacturer()
    print("[PASS] BatteryManufacturerDecoder")
    try testBatteryUsageStore()
    print("[PASS] BatteryUsageStore")
    print("ALL 3 SELF-TEST SUITES PASSED")
} catch {
    fputs("SELF-TEST FAILED: \(error)\n", stderr)
    exit(1)
}
