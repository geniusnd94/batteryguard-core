import Foundation

public enum BatteryManufacturer: String, Codable, Equatable, Hashable, Sendable, CaseIterable {
    case desay
    case sunwoda
    case simplo
    case atl
    case lgChem
    case murataSony
    case samsungSDI
    case unknown
    case unavailableOnStandardIOS

    public var displayName: String {
        switch self {
        case .desay:
            return "Huizhou Desay Battery (Desay)"
        case .sunwoda:
            return "Sunwoda Electronic"
        case .simplo:
            return "Simplo Technology (SMP)"
        case .atl:
            return "Amperex Technology Limited (ATL)"
        case .lgChem:
            return "LG Chem / LG Energy Solution"
        case .murataSony:
            return "Murata / Sony Energy"
        case .samsungSDI:
            return "Samsung SDI"
        case .unknown:
            return "Unknown Manufacturer"
        case .unavailableOnStandardIOS:
            return "Restricted on Standard iOS"
        }
    }

    public var shortCode: String {
        switch self {
        case .desay: return "DESAY"
        case .sunwoda: return "SUNWODA"
        case .simplo: return "SIMPLO"
        case .atl: return "ATL"
        case .lgChem: return "LG"
        case .murataSony: return "MURATA"
        case .samsungSDI: return "SDI"
        case .unknown: return "UNKNOWN"
        case .unavailableOnStandardIOS: return "N/A"
        }
    }
}

public struct BatteryManufacturerResult: Codable, Equatable, Hashable, Sendable {
    public enum Source: String, Codable, Equatable, Hashable, Sendable {
        case analyticsFile
        case diagnosticsExport
        case manualSerial
        case unavailable
    }

    public let manufacturer: BatteryManufacturer
    public let rawIdentifier: String?
    public let serialNumber: String?
    public let source: Source

    public init(
        manufacturer: BatteryManufacturer,
        rawIdentifier: String? = nil,
        serialNumber: String? = nil,
        source: Source
    ) {
        self.manufacturer = manufacturer
        self.rawIdentifier = rawIdentifier
        self.serialNumber = serialNumber
        self.source = source
    }

    public static let unavailable = BatteryManufacturerResult(
        manufacturer: .unavailableOnStandardIOS,
        rawIdentifier: nil,
        serialNumber: nil,
        source: .unavailable
    )
}

public enum BatteryManufacturerDecoder {
    private static let serialPrefixTable: [(prefix: String, manufacturer: BatteryManufacturer)] = [
        ("F8Y", .desay),
        ("DTP", .desay),
        ("C02", .desay),
        ("HUA", .desay),
        ("HUI", .desay),
        ("F5D", .sunwoda),
        ("SWD", .sunwoda),
        ("F5G", .sunwoda),
        ("SMP", .simplo),
        ("F8N", .simplo),
        ("C7G", .simplo),
        ("ATL", .atl),
        ("LGC", .lgChem),
        ("SNY", .murataSony),
        ("MUR", .murataSony),
        ("SDI", .samsungSDI)
    ]

    public static func decode(
        manufacturerName: String?,
        serialNumber: String?,
        source: BatteryManufacturerResult.Source
    ) -> BatteryManufacturerResult {
        let trimmedName = manufacturerName?.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedSerial = serialNumber?.trimmingCharacters(in: .whitespacesAndNewlines)
        let hasName = trimmedName.map { !$0.isEmpty } ?? false
        let hasSerial = trimmedSerial.map { !$0.isEmpty } ?? false

        if !hasName && !hasSerial {
            return .unavailable
        }

        if let name = trimmedName, !name.isEmpty, let matched = matchManufacturerString(name) {
            return BatteryManufacturerResult(
                manufacturer: matched,
                rawIdentifier: name,
                serialNumber: hasSerial ? trimmedSerial : nil,
                source: source
            )
        }

        if let serial = trimmedSerial, !serial.isEmpty {
            let upper = serial.uppercased()
            for entry in serialPrefixTable where upper.hasPrefix(entry.prefix) {
                return BatteryManufacturerResult(
                    manufacturer: entry.manufacturer,
                    rawIdentifier: hasName ? trimmedName : entry.prefix,
                    serialNumber: serial,
                    source: source
                )
            }
        }

        return BatteryManufacturerResult(
            manufacturer: .unknown,
            rawIdentifier: hasName ? trimmedName : trimmedSerial,
            serialNumber: hasSerial ? trimmedSerial : nil,
            source: source
        )
    }

    private static func matchManufacturerString(_ raw: String) -> BatteryManufacturer? {
        let lower = raw.lowercased()
        if lower.contains("desay") || lower.contains("huizhou") {
            return .desay
        }
        if lower.contains("sunwoda") || lower.contains("swd") {
            return .sunwoda
        }
        if lower.contains("simplo") || lower.contains("smp") {
            return .simplo
        }
        if lower.contains("atl") || lower.contains("amperex") {
            return .atl
        }
        if lower.contains("lg") {
            return .lgChem
        }
        if lower.contains("murata") || lower.contains("sony") {
            return .murataSony
        }
        if lower.contains("sdi") || lower.contains("samsung") {
            return .samsungSDI
        }
        return nil
    }
}
