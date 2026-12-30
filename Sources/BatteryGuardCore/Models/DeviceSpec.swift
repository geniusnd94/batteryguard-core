import Darwin
import Foundation

public struct DeviceSpec: Identifiable, Codable, Equatable, Hashable, Sendable {
    public var id: String { identifier }
    public let identifier: String
    public let displayName: String
    public let designCapacitymAh: Int
    public let nominalVoltage: Double
    public let wattHours: Double

    public init(
        identifier: String,
        displayName: String,
        designCapacitymAh: Int,
        nominalVoltage: Double,
        wattHours: Double
    ) {
        self.identifier = identifier
        self.displayName = displayName
        self.designCapacitymAh = designCapacitymAh
        self.nominalVoltage = nominalVoltage
        self.wattHours = wattHours
    }
}

public enum DeviceCatalog {
    public static let iPhone12ProMax = DeviceSpec(
        identifier: "iPhone13,4",
        displayName: "iPhone 12 Pro Max",
        designCapacitymAh: 3687,
        nominalVoltage: 3.83,
        wattHours: 14.13
    )

    public static let allDevices: [DeviceSpec] = [
        // iPhone 11 series
        DeviceSpec(identifier: "iPhone12,1", displayName: "iPhone 11", designCapacitymAh: 3110, nominalVoltage: 3.83, wattHours: 11.91),
        DeviceSpec(identifier: "iPhone12,3", displayName: "iPhone 11 Pro", designCapacitymAh: 3046, nominalVoltage: 3.83, wattHours: 11.67),
        DeviceSpec(identifier: "iPhone12,5", displayName: "iPhone 11 Pro Max", designCapacitymAh: 3969, nominalVoltage: 3.79, wattHours: 15.04),

        // iPhone 12 series
        DeviceSpec(identifier: "iPhone13,1", displayName: "iPhone 12 mini", designCapacitymAh: 2227, nominalVoltage: 3.85, wattHours: 8.57),
        DeviceSpec(identifier: "iPhone13,2", displayName: "iPhone 12", designCapacitymAh: 2815, nominalVoltage: 3.83, wattHours: 10.78),
        DeviceSpec(identifier: "iPhone13,3", displayName: "iPhone 12 Pro", designCapacitymAh: 2815, nominalVoltage: 3.83, wattHours: 10.78),
        iPhone12ProMax,

        // iPhone 13 series
        DeviceSpec(identifier: "iPhone14,4", displayName: "iPhone 13 mini", designCapacitymAh: 2406, nominalVoltage: 3.88, wattHours: 9.34),
        DeviceSpec(identifier: "iPhone14,5", displayName: "iPhone 13", designCapacitymAh: 3227, nominalVoltage: 3.84, wattHours: 12.41),
        DeviceSpec(identifier: "iPhone14,2", displayName: "iPhone 13 Pro", designCapacitymAh: 3095, nominalVoltage: 3.87, wattHours: 11.97),
        DeviceSpec(identifier: "iPhone14,3", displayName: "iPhone 13 Pro Max", designCapacitymAh: 4352, nominalVoltage: 3.85, wattHours: 16.75),

        // iPhone 14 series
        DeviceSpec(identifier: "iPhone14,7", displayName: "iPhone 14", designCapacitymAh: 3279, nominalVoltage: 3.87, wattHours: 12.68),
        DeviceSpec(identifier: "iPhone14,8", displayName: "iPhone 14 Plus", designCapacitymAh: 4325, nominalVoltage: 3.86, wattHours: 16.68),
        DeviceSpec(identifier: "iPhone15,2", displayName: "iPhone 14 Pro", designCapacitymAh: 3200, nominalVoltage: 3.87, wattHours: 12.38),
        DeviceSpec(identifier: "iPhone15,3", displayName: "iPhone 14 Pro Max", designCapacitymAh: 4323, nominalVoltage: 3.86, wattHours: 16.68),

        // iPhone 15 series
        DeviceSpec(identifier: "iPhone15,4", displayName: "iPhone 15", designCapacitymAh: 3349, nominalVoltage: 3.88, wattHours: 12.98),
        DeviceSpec(identifier: "iPhone15,5", displayName: "iPhone 15 Plus", designCapacitymAh: 4383, nominalVoltage: 3.87, wattHours: 16.95),
        DeviceSpec(identifier: "iPhone16,1", displayName: "iPhone 15 Pro", designCapacitymAh: 3274, nominalVoltage: 3.88, wattHours: 12.70),
        DeviceSpec(identifier: "iPhone16,2", displayName: "iPhone 15 Pro Max", designCapacitymAh: 4422, nominalVoltage: 3.88, wattHours: 17.11),

        // iPhone 16 series
        DeviceSpec(identifier: "iPhone17,3", displayName: "iPhone 16", designCapacitymAh: 3561, nominalVoltage: 3.89, wattHours: 13.84),
        DeviceSpec(identifier: "iPhone17,4", displayName: "iPhone 16 Plus", designCapacitymAh: 4674, nominalVoltage: 3.88, wattHours: 18.11),
        DeviceSpec(identifier: "iPhone17,1", displayName: "iPhone 16 Pro", designCapacitymAh: 3582, nominalVoltage: 3.89, wattHours: 13.94),
        DeviceSpec(identifier: "iPhone17,2", displayName: "iPhone 16 Pro Max", designCapacitymAh: 4685, nominalVoltage: 3.89, wattHours: 18.23)
    ]

    public static func lookup(identifier: String) -> DeviceSpec? {
        let normalized = identifier.trimmingCharacters(in: .whitespacesAndNewlines)
        return allDevices.first { $0.identifier.caseInsensitiveCompare(normalized) == .orderedSame }
    }

    public static func currentDeviceIdentifier() -> String {
        var systemInfo = utsname()
        uname(&systemInfo)
        let machine = withUnsafePointer(to: &systemInfo.machine) {
            $0.withMemoryRebound(to: CChar.self, capacity: Int(_SYS_NAMELEN)) {
                String(cString: $0)
            }
        }
        if let known = lookup(identifier: machine) {
            return known.identifier
        }
        // Simulator / macOS / unrecognized host defaults cleanly to iPhone 12 Pro Max
        return iPhone12ProMax.identifier
    }

    public static func currentDeviceSpec() -> DeviceSpec {
        lookup(identifier: currentDeviceIdentifier()) ?? iPhone12ProMax
    }
}
