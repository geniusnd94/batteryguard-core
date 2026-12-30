import Foundation

public enum BatteryHealthGrade: String, Codable, Equatable, Hashable, Sendable {
    case excellent
    case good
    case fair
    case serviceRecommended
}

public struct BatteryHealthReport: Identifiable, Codable, Equatable, Hashable, Sendable {
    public let id: UUID
    public let parsedAt: Date
    public let analyticsTimestamp: Date?
    public let deviceIdentifier: String
    public let designCapacitymAh: Int
    public let nominalChargeCapacitymAh: Int
    public let appleRawMaxCapacitymAh: Int?
    public let appleReportedMaxPercent: Int?
    public let cycleCount: Int
    public let maximumFCCmAh: Int?
    public let minimumFCCmAh: Int?
    public let averageTemperatureC: Double?
    public let maximumTemperatureC: Double?
    public let minimumTemperatureC: Double?
    public let dailyMaxSoC: Int?
    public let dailyMinSoC: Int?
    public let totalOperatingHours: Double?
    public let osVersion: String?
    public let manufacturerResult: BatteryManufacturerResult
    public let sourceFileName: String?
    public let isSampleData: Bool

    public init(
        id: UUID = UUID(),
        parsedAt: Date = Date(),
        analyticsTimestamp: Date? = nil,
        deviceIdentifier: String,
        designCapacitymAh: Int,
        nominalChargeCapacitymAh: Int,
        appleRawMaxCapacitymAh: Int? = nil,
        appleReportedMaxPercent: Int? = nil,
        cycleCount: Int,
        maximumFCCmAh: Int? = nil,
        minimumFCCmAh: Int? = nil,
        averageTemperatureC: Double? = nil,
        maximumTemperatureC: Double? = nil,
        minimumTemperatureC: Double? = nil,
        dailyMaxSoC: Int? = nil,
        dailyMinSoC: Int? = nil,
        totalOperatingHours: Double? = nil,
        osVersion: String? = nil,
        manufacturerResult: BatteryManufacturerResult = .unavailable,
        sourceFileName: String? = nil,
        isSampleData: Bool = false
    ) {
        self.id = id
        self.parsedAt = parsedAt
        self.analyticsTimestamp = analyticsTimestamp
        self.deviceIdentifier = deviceIdentifier
        self.designCapacitymAh = designCapacitymAh
        self.nominalChargeCapacitymAh = nominalChargeCapacitymAh
        self.appleRawMaxCapacitymAh = appleRawMaxCapacitymAh
        self.appleReportedMaxPercent = appleReportedMaxPercent
        self.cycleCount = cycleCount
        self.maximumFCCmAh = maximumFCCmAh
        self.minimumFCCmAh = minimumFCCmAh
        self.averageTemperatureC = averageTemperatureC
        self.maximumTemperatureC = maximumTemperatureC
        self.minimumTemperatureC = minimumTemperatureC
        self.dailyMaxSoC = dailyMaxSoC
        self.dailyMinSoC = dailyMinSoC
        self.totalOperatingHours = totalOperatingHours
        self.osVersion = osVersion
        self.manufacturerResult = manufacturerResult
        self.sourceFileName = sourceFileName
        self.isSampleData = isSampleData
    }

    public var actualHealthPercent: Double {
        guard designCapacitymAh > 0 else { return 0 }
        let raw = (Double(nominalChargeCapacitymAh) / Double(designCapacitymAh)) * 100.0
        return min(max(raw, 0.0), 105.0)
    }

    public var wearPercent: Double {
        max(0.0, 100.0 - actualHealthPercent)
    }

    public var healthGrade: BatteryHealthGrade {
        let pct = actualHealthPercent
        if pct >= 90.0 {
            return .excellent
        } else if pct >= 80.0 {
            return .good
        } else if pct >= 70.0 {
            return .fair
        } else {
            return .serviceRecommended
        }
    }

    public func withManufacturerResult(_ result: BatteryManufacturerResult) -> BatteryHealthReport {
        BatteryHealthReport(
            id: id,
            parsedAt: parsedAt,
            analyticsTimestamp: analyticsTimestamp,
            deviceIdentifier: deviceIdentifier,
            designCapacitymAh: designCapacitymAh,
            nominalChargeCapacitymAh: nominalChargeCapacitymAh,
            appleRawMaxCapacitymAh: appleRawMaxCapacitymAh,
            appleReportedMaxPercent: appleReportedMaxPercent,
            cycleCount: cycleCount,
            maximumFCCmAh: maximumFCCmAh,
            minimumFCCmAh: minimumFCCmAh,
            averageTemperatureC: averageTemperatureC,
            maximumTemperatureC: maximumTemperatureC,
            minimumTemperatureC: minimumTemperatureC,
            dailyMaxSoC: dailyMaxSoC,
            dailyMinSoC: dailyMinSoC,
            totalOperatingHours: totalOperatingHours,
            osVersion: osVersion,
            manufacturerResult: result,
            sourceFileName: sourceFileName,
            isSampleData: isSampleData
        )
    }

    public static func sampleIPhone12ProMax() -> BatteryHealthReport {
        BatteryHealthReport(
            parsedAt: Date(),
            analyticsTimestamp: Date().addingTimeInterval(-3600 * 6),
            deviceIdentifier: DeviceCatalog.iPhone12ProMax.identifier,
            designCapacitymAh: DeviceCatalog.iPhone12ProMax.designCapacitymAh,
            nominalChargeCapacitymAh: 3245,
            appleRawMaxCapacitymAh: 3280,
            appleReportedMaxPercent: 89,
            cycleCount: 486,
            maximumFCCmAh: 3695,
            minimumFCCmAh: 3210,
            averageTemperatureC: 29.4,
            maximumTemperatureC: 37.2,
            minimumTemperatureC: 21.8,
            dailyMaxSoC: 98,
            dailyMinSoC: 24,
            totalOperatingHours: 4820,
            osVersion: "iPhone OS 18.1",
            manufacturerResult: .unavailable,
            sourceFileName: "Sample-Analytics-iPhone12ProMax.ips",
            isSampleData: true
        )
    }
}
