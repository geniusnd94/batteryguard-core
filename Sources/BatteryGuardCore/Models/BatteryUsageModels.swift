import Foundation

public enum BatteryChargingState: String, Codable, Equatable, Hashable, Sendable {
    case unknown
    case unplugged
    case charging
    case full
}

public enum ThermalCondition: String, Codable, Equatable, Hashable, Sendable {
    case nominal
    case fair
    case serious
    case critical
}

public struct BatterySample: Identifiable, Codable, Equatable, Hashable, Sendable {
    public let id: UUID
    public let timestamp: Date
    public let levelPercent: Double
    public let state: BatteryChargingState
    public let isLowPowerMode: Bool
    public let thermalCondition: ThermalCondition

    public init(
        id: UUID = UUID(),
        timestamp: Date = Date(),
        levelPercent: Double,
        state: BatteryChargingState,
        isLowPowerMode: Bool = false,
        thermalCondition: ThermalCondition = .nominal
    ) {
        self.id = id
        self.timestamp = timestamp
        self.levelPercent = min(max(levelPercent, 0.0), 100.0)
        self.state = state
        self.isLowPowerMode = isLowPowerMode
        self.thermalCondition = thermalCondition
    }
}

public struct ChargingSession: Identifiable, Codable, Equatable, Hashable, Sendable {
    public let id: UUID
    public let startDate: Date
    public let endDate: Date
    public let startPercent: Double
    public let endPercent: Double
    public let peakPercent: Double

    public var durationSeconds: TimeInterval {
        max(0, endDate.timeIntervalSince(startDate))
    }

    public var gainedPercent: Double {
        max(0, peakPercent - startPercent)
    }

    public init(
        id: UUID = UUID(),
        startDate: Date,
        endDate: Date,
        startPercent: Double,
        endPercent: Double,
        peakPercent: Double
    ) {
        self.id = id
        self.startDate = startDate
        self.endDate = endDate
        self.startPercent = startPercent
        self.endPercent = endPercent
        self.peakPercent = peakPercent
    }
}

public struct BatteryUsageSummary: Equatable, Sendable {
    public let timeSinceLastUnplugSeconds: TimeInterval?
    public let averageDrainPercentPerHour: Double?
    public let averageChargePercentPerHour: Double?
    public let estimatedTimeRemainingSeconds: TimeInterval?
    public let estimatedTimeToFullSeconds: TimeInterval?
    public let sessions: [ChargingSession]
    public let samples24h: [BatterySample]
    public let samples7d: [BatterySample]

    public init(
        timeSinceLastUnplugSeconds: TimeInterval?,
        averageDrainPercentPerHour: Double?,
        averageChargePercentPerHour: Double?,
        estimatedTimeRemainingSeconds: TimeInterval?,
        estimatedTimeToFullSeconds: TimeInterval?,
        sessions: [ChargingSession],
        samples24h: [BatterySample],
        samples7d: [BatterySample]
    ) {
        self.timeSinceLastUnplugSeconds = timeSinceLastUnplugSeconds
        self.averageDrainPercentPerHour = averageDrainPercentPerHour
        self.averageChargePercentPerHour = averageChargePercentPerHour
        self.estimatedTimeRemainingSeconds = estimatedTimeRemainingSeconds
        self.estimatedTimeToFullSeconds = estimatedTimeToFullSeconds
        self.sessions = sessions
        self.samples24h = samples24h
        self.samples7d = samples7d
    }
}
