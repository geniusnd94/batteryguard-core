import XCTest
@testable import BatteryGuardCore

final class BatteryUsageStoreTests: XCTestCase {
    func testPersistenceDrainRateAndChargingSessionCalculation() {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("BatteryUsageStoreTests-\(UUID().uuidString)")
        let fileURL = tempDir.appendingPathComponent("usage.json")
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let now = Date()
        let store = BatteryUsageStore(storageURL: fileURL)

        let samples = [
            BatterySample(timestamp: now.addingTimeInterval(-6 * 3600), levelPercent: 40, state: .charging),
            BatterySample(timestamp: now.addingTimeInterval(-5 * 3600), levelPercent: 80, state: .charging),
            BatterySample(timestamp: now.addingTimeInterval(-4 * 3600), levelPercent: 100, state: .full),
            BatterySample(timestamp: now.addingTimeInterval(-3 * 3600), levelPercent: 95, state: .unplugged),
            BatterySample(timestamp: now.addingTimeInterval(-2 * 3600), levelPercent: 85, state: .unplugged),
            BatterySample(timestamp: now.addingTimeInterval(-1 * 3600), levelPercent: 75, state: .unplugged),
            BatterySample(timestamp: now, levelPercent: 65, state: .unplugged)
        ]

        store.recordBatch(samples)

        // Reload from disk to verify persistence round-trip
        let reloaded = BatteryUsageStore(storageURL: fileURL)
        XCTAssertEqual(reloaded.allSamples().count, 7)

        let summary = reloaded.summary(referenceDate: now)
        XCTAssertEqual(summary.sessions.count, 1)
        XCTAssertEqual(summary.sessions.first?.startPercent ?? 0, 40, accuracy: 0.1)
        XCTAssertEqual(summary.sessions.first?.peakPercent ?? 0, 100, accuracy: 0.1)

        // Drain rate from 95 -> 65 over 3 hours = 10%/hr
        XCTAssertEqual(summary.averageDrainPercentPerHour ?? 0, 10.0, accuracy: 0.05)
        // Charge rate from 40 -> 100 over 2 hours = 30%/hr
        XCTAssertEqual(summary.averageChargePercentPerHour ?? 0, 30.0, accuracy: 0.05)
        // Remaining from 65% at 10%/hr = 6.5 hours = 23,400 seconds
        XCTAssertEqual(summary.estimatedTimeRemainingSeconds ?? 0, 23_400, accuracy: 10)
        // Time since unplug (~3 hours)
        XCTAssertEqual(summary.timeSinceLastUnplugSeconds ?? 0, 3 * 3600, accuracy: 5)
    }
}
