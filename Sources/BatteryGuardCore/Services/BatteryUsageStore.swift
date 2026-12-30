import Foundation

public final class BatteryUsageStore: @unchecked Sendable {
    public let storageURL: URL
    private let retentionDays: TimeInterval = 14
    private let lock = NSLock()
    private var samples: [BatterySample] = []

    public init(storageURL: URL) {
        self.storageURL = storageURL
        load()
    }

    public func allSamples() -> [BatterySample] {
        lock.lock()
        defer { lock.unlock() }
        return samples
    }

    public func record(_ sample: BatterySample) {
        lock.lock()
        defer { lock.unlock() }

        if let last = samples.last {
            let deltaT = abs(sample.timestamp.timeIntervalSince(last.timestamp))
            let sameLevel = abs(sample.levelPercent - last.levelPercent) < 0.05
            if deltaT < 60 && sameLevel && sample.state == last.state {
                return
            }
        }

        samples.append(sample)
        samples.sort { $0.timestamp < $1.timestamp }
        pruneLocked(referenceDate: sample.timestamp)
        saveLocked()
    }

    public func recordBatch(_ newSamples: [BatterySample]) {
        lock.lock()
        defer { lock.unlock() }

        samples.append(contentsOf: newSamples)
        samples.sort { $0.timestamp < $1.timestamp }
        if let latest = samples.last?.timestamp {
            pruneLocked(referenceDate: latest)
        }
        saveLocked()
    }

    public func clearAll() {
        lock.lock()
        defer { lock.unlock() }
        samples.removeAll()
        try? FileManager.default.removeItem(at: storageURL)
    }

    public func exportJSON() throws -> Data {
        lock.lock()
        let copy = samples
        lock.unlock()
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return try encoder.encode(copy)
    }

    public func seedSampleHistoryIfNeeded(referenceDate: Date = Date()) {
        lock.lock()
        let isEmpty = samples.isEmpty
        lock.unlock()
        guard isEmpty else { return }

        var generated: [BatterySample] = []
        // Simulate a realistic 24-hour cycle: charge overnight 8h->100%, then drain over day
        let start = referenceDate.addingTimeInterval(-24 * 3600)
        for hourOffset in stride(from: 0, through: 24, by: 1) {
            let ts = start.addingTimeInterval(Double(hourOffset) * 3600)
            let level: Double
            let state: BatteryChargingState
            if hourOffset < 4 {
                level = min(100, 35 + Double(hourOffset) * 18)
                state = level >= 100 ? .full : .charging
            } else {
                let hoursUnplugged = Double(hourOffset - 4)
                level = max(24, 100 - hoursUnplugged * 3.8)
                state = .unplugged
            }
            generated.append(
                BatterySample(
                    timestamp: ts,
                    levelPercent: level.rounded(),
                    state: state,
                    isLowPowerMode: level <= 25,
                    thermalCondition: .nominal
                )
            )
        }
        recordBatch(generated)
    }

    public func summary(referenceDate: Date = Date()) -> BatteryUsageSummary {
        lock.lock()
        let snapshot = samples
        lock.unlock()

        let cutoff24h = referenceDate.addingTimeInterval(-24 * 3600)
        let cutoff7d = referenceDate.addingTimeInterval(-7 * 24 * 3600)

        let samples24h = snapshot.filter { $0.timestamp >= cutoff24h }
        let samples7d = snapshot.filter { $0.timestamp >= cutoff7d }

        let sessions = extractChargingSessions(from: snapshot)
        let timeSinceUnplug = computeTimeSinceLastUnplug(from: snapshot, referenceDate: referenceDate)
        let drainRate = computeAverageDrainPercentPerHour(from: samples7d)
        let chargeRate = computeAverageChargePercentPerHour(from: samples7d)

        var etaRemaining: TimeInterval?
        var etaToFull: TimeInterval?

        if let latest = snapshot.last {
            if latest.state == .unplugged, let drain = drainRate, drain > 0.1 {
                etaRemaining = (latest.levelPercent / drain) * 3600.0
            } else if latest.state == .charging, let charge = chargeRate, charge > 0.5, latest.levelPercent < 100 {
                etaToFull = ((100.0 - latest.levelPercent) / charge) * 3600.0
            }
        }

        return BatteryUsageSummary(
            timeSinceLastUnplugSeconds: timeSinceUnplug,
            averageDrainPercentPerHour: drainRate,
            averageChargePercentPerHour: chargeRate,
            estimatedTimeRemainingSeconds: etaRemaining,
            estimatedTimeToFullSeconds: etaToFull,
            sessions: sessions.reversed(),
            samples24h: samples24h,
            samples7d: samples7d
        )
    }

    private func computeTimeSinceLastUnplug(
        from samples: [BatterySample],
        referenceDate: Date
    ) -> TimeInterval? {
        guard let last = samples.last, last.state == .unplugged else {
            return nil
        }
        var unplugStart = last.timestamp
        for sample in samples.reversed() {
            if sample.state == .unplugged {
                unplugStart = sample.timestamp
            } else {
                break
            }
        }
        return max(0, referenceDate.timeIntervalSince(unplugStart))
    }

    private func computeAverageDrainPercentPerHour(from samples: [BatterySample]) -> Double? {
        guard samples.count >= 2 else { return nil }
        var totalDrop: Double = 0
        var totalHours: Double = 0

        for idx in 1..<samples.count {
            let prev = samples[idx - 1]
            let curr = samples[idx]
            guard prev.state == .unplugged && curr.state == .unplugged else { continue }
            let hours = curr.timestamp.timeIntervalSince(prev.timestamp) / 3600.0
            guard hours > 0 && hours <= 12 else { continue }
            let drop = prev.levelPercent - curr.levelPercent
            if drop >= 0 {
                totalDrop += drop
                totalHours += hours
            }
        }
        guard totalHours >= 0.1 else { return nil }
        return totalDrop / totalHours
    }

    private func computeAverageChargePercentPerHour(from samples: [BatterySample]) -> Double? {
        guard samples.count >= 2 else { return nil }
        var totalGain: Double = 0
        var totalHours: Double = 0

        for idx in 1..<samples.count {
            let prev = samples[idx - 1]
            let curr = samples[idx]
            guard prev.state == .charging && (curr.state == .charging || curr.state == .full) else { continue }
            let hours = curr.timestamp.timeIntervalSince(prev.timestamp) / 3600.0
            guard hours > 0 && hours <= 6 else { continue }
            let gain = curr.levelPercent - prev.levelPercent
            if gain > 0 {
                totalGain += gain
                totalHours += hours
            }
        }
        guard totalHours >= 0.05 else { return nil }
        return totalGain / totalHours
    }

    private func extractChargingSessions(from samples: [BatterySample]) -> [ChargingSession] {
        var result: [ChargingSession] = []
        var activeStart: BatterySample?
        var peakPercent: Double = 0
        var lastChargingSample: BatterySample?

        for sample in samples {
            let isPlugged = sample.state == .charging || sample.state == .full
            if isPlugged {
                if activeStart == nil {
                    activeStart = sample
                    peakPercent = sample.levelPercent
                } else {
                    peakPercent = max(peakPercent, sample.levelPercent)
                }
                lastChargingSample = sample
            } else if let start = activeStart, let end = lastChargingSample {
                if peakPercent - start.levelPercent >= 1.0 || end.timestamp.timeIntervalSince(start.timestamp) >= 120 {
                    result.append(
                        ChargingSession(
                            startDate: start.timestamp,
                            endDate: end.timestamp,
                            startPercent: start.levelPercent,
                            endPercent: end.levelPercent,
                            peakPercent: peakPercent
                        )
                    )
                }
                activeStart = nil
                lastChargingSample = nil
                peakPercent = 0
            }
        }

        if let start = activeStart, let end = lastChargingSample {
            result.append(
                ChargingSession(
                    startDate: start.timestamp,
                    endDate: end.timestamp,
                    startPercent: start.levelPercent,
                    endPercent: end.levelPercent,
                    peakPercent: peakPercent
                )
            )
        }

        return result
    }

    private func pruneLocked(referenceDate: Date) {
        let cutoff = referenceDate.addingTimeInterval(-retentionDays * 24 * 3600)
        samples.removeAll { $0.timestamp < cutoff }
    }

    private func load() {
        guard let data = try? Data(contentsOf: storageURL) else { return }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        if let decoded = try? decoder.decode([BatterySample].self, from: data) {
            samples = decoded.sorted { $0.timestamp < $1.timestamp }
        }
    }

    private func saveLocked() {
        let parent = storageURL.deletingLastPathComponent()
        try? FileManager.default.createDirectory(at: parent, withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        if let data = try? encoder.encode(samples) {
            try? data.write(to: storageURL, options: [.atomic])
        }
    }
}
