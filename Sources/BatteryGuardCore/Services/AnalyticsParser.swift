import Foundation

public enum AnalyticsParserError: Error, Equatable, Sendable {
    case emptyData
    case unreadableFile
    case noBatteryMetricsFound
}

public enum AnalyticsParser {
    public static func parse(
        fileURL: URL,
        fallbackDevice: DeviceSpec = DeviceCatalog.iPhone12ProMax
    ) throws -> BatteryHealthReport {
        let data: Data
        do {
            data = try Data(contentsOf: fileURL)
        } catch {
            throw AnalyticsParserError.unreadableFile
        }
        return try parse(
            data: data,
            fileName: fileURL.lastPathComponent,
            fallbackDevice: fallbackDevice
        )
    }

    public static func parse(
        data: Data,
        fileName: String? = nil,
        fallbackDevice: DeviceSpec = DeviceCatalog.iPhone12ProMax
    ) throws -> BatteryHealthReport {
        guard !data.isEmpty else {
            throw AnalyticsParserError.emptyData
        }

        // 1. Try Property List (.plist XML or binary from Mac diagnostic tools)
        if let plistReport = tryParsePlist(
            data: data,
            fileName: fileName,
            fallbackDevice: fallbackDevice
        ) {
            return plistReport
        }

        guard let text = String(data: data, encoding: .utf8)
            ?? String(data: data, encoding: .isoLatin1) else {
            throw AnalyticsParserError.unreadableFile
        }

        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            throw AnalyticsParserError.emptyData
        }

        // 2. Try Apple Analytics NDJSON / JSON (.ips, .ips.ca.synced, .json, .txt)
        var collector = MetricsCollector(fallbackDevice: fallbackDevice)
        let lines = trimmed.components(separatedBy: .newlines)

        for rawLine in lines {
            let line = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !line.isEmpty, let lineData = line.data(using: .utf8) else { continue }
            if let jsonObject = try? JSONSerialization.jsonObject(with: lineData) as? [String: Any] {
                collector.ingest(dictionary: jsonObject)
            }
        }

        // Also support pretty-printed single JSON document if line-by-line missed nested structure
        if !collector.hasMinimumBatteryData,
           let wholeJson = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
            collector.ingest(dictionary: wholeJson)
        }

        // 3. Regex fallback on raw text if malformed JSON lines prevented full parsing
        if !collector.hasMinimumBatteryData {
            collector.ingestRawTextRegex(trimmed)
        }

        guard collector.hasMinimumBatteryData else {
            throw AnalyticsParserError.noBatteryMetricsFound
        }

        return collector.buildReport(
            fileName: fileName,
            manufacturerSource: .analyticsFile
        )
    }

    private static func tryParsePlist(
        data: Data,
        fileName: String?,
        fallbackDevice: DeviceSpec
    ) -> BatteryHealthReport? {
        var format = PropertyListSerialization.PropertyListFormat.xml
        guard let plist = try? PropertyListSerialization.propertyList(
            from: data,
            options: [],
            format: &format
        ) as? [String: Any] else {
            return nil
        }

        var collector = MetricsCollector(fallbackDevice: fallbackDevice)
        collector.ingest(dictionary: plist)

        guard collector.hasMinimumBatteryData else {
            return nil
        }
        return collector.buildReport(
            fileName: fileName,
            manufacturerSource: .diagnosticsExport
        )
    }

    public static func normalizeTemperatureC(_ rawValue: Double) -> Double {
        if rawValue > 1000.0 {
            return rawValue / 100.0
        } else if rawValue > 100.0 {
            return rawValue / 10.0
        }
        return rawValue
    }
}

private struct MetricsCollector {
    let fallbackDevice: DeviceSpec

    var deviceIdentifier: String?
    var osVersion: String?
    var analyticsTimestamp: Date?

    var designCapacitymAh: Int?
    var nominalChargeCapacitymAh: Int?
    var appleRawMaxCapacitymAh: Int?
    var appleReportedMaxPercent: Int?
    var cycleCount: Int?
    var maximumFCCmAh: Int?
    var minimumFCCmAh: Int?
    var averageTemperatureC: Double?
    var maximumTemperatureC: Double?
    var minimumTemperatureC: Double?
    var dailyMaxSoC: Int?
    var dailyMinSoC: Int?
    var totalOperatingHours: Double?

    var manufacturerName: String?
    var batterySerialNumber: String?

    var hasMinimumBatteryData: Bool {
        nominalChargeCapacitymAh != nil
            || appleRawMaxCapacitymAh != nil
            || (appleReportedMaxPercent != nil && cycleCount != nil)
    }

    init(fallbackDevice: DeviceSpec) {
        self.fallbackDevice = fallbackDevice
    }

    mutating func ingest(dictionary: [String: Any]) {
        extractFields(from: dictionary)
        if let message = dictionary["message"] as? [String: Any] {
            extractFields(from: message)
        }
        if let payload = dictionary["payload"] as? [String: Any] {
            extractFields(from: payload)
        }
        if let battery = dictionary["AppleSmartBattery"] as? [String: Any] {
            extractFields(from: battery)
        }
        for value in dictionary.values {
            if let nested = value as? [String: Any] {
                if nested["last_value_NominalChargeCapacity"] != nil
                    || nested["NominalChargeCapacity"] != nil
                    || nested["AppleRawMaxCapacity"] != nil
                    || nested["CycleCount"] != nil
                    || nested["last_value_CycleCount"] != nil {
                    extractFields(from: nested)
                }
            }
        }
    }

    private mutating func extractFields(from dict: [String: Any]) {
        if deviceIdentifier == nil {
            deviceIdentifier = firstString(in: dict, keys: [
                "hardware_model", "product", "ProductType", "device_model", "machine_config"
            ])
        }
        if osVersion == nil {
            osVersion = firstString(in: dict, keys: [
                "os_version", "ProductVersion", "osVersion", "build_version"
            ])
        }
        if analyticsTimestamp == nil,
           let tsString = firstString(in: dict, keys: ["timestamp", "timeStamp", "date"]) {
            analyticsTimestamp = parseDate(tsString)
        }

        if let val = firstInt(in: dict, keys: [
            "last_value_DesignCapacity", "DesignCapacity", "BatteryDesignCapacity"
        ]) {
            designCapacitymAh = val
        }
        if let val = firstInt(in: dict, keys: [
            "last_value_NominalChargeCapacity", "NominalChargeCapacity"
        ]) {
            nominalChargeCapacitymAh = val
        }
        if let val = firstInt(in: dict, keys: [
            "last_value_AppleRawMaxCapacity", "AppleRawMaxCapacity", "MaxCapacity"
        ]) {
            appleRawMaxCapacitymAh = val
        }
        if let val = firstInt(in: dict, keys: [
            "last_value_MaximumCapacityPercent", "MaximumCapacityPercent"
        ]) {
            appleReportedMaxPercent = val
        }
        if let val = firstInt(in: dict, keys: [
            "last_value_CycleCount", "CycleCount"
        ]) {
            cycleCount = val
        }
        if let val = firstInt(in: dict, keys: [
            "last_value_MaximumFCC", "MaximumFCC"
        ]) {
            maximumFCCmAh = val
        }
        if let val = firstInt(in: dict, keys: [
            "last_value_MinimumFCC", "MinimumFCC"
        ]) {
            minimumFCCmAh = val
        }
        if let val = firstDouble(in: dict, keys: [
            "last_value_AverageTemperature", "AverageTemperature", "Temperature"
        ]) {
            averageTemperatureC = AnalyticsParser.normalizeTemperatureC(val)
        }
        if let val = firstDouble(in: dict, keys: [
            "last_value_MaximumTemperature", "MaximumTemperature"
        ]) {
            maximumTemperatureC = AnalyticsParser.normalizeTemperatureC(val)
        }
        if let val = firstDouble(in: dict, keys: [
            "last_value_MinimumTemperature", "MinimumTemperature"
        ]) {
            minimumTemperatureC = AnalyticsParser.normalizeTemperatureC(val)
        }
        if let val = firstInt(in: dict, keys: [
            "last_value_DailyMaxSoc", "DailyMaxSoc"
        ]) {
            dailyMaxSoC = val
        }
        if let val = firstInt(in: dict, keys: [
            "last_value_DailyMinSoc", "DailyMinSoc"
        ]) {
            dailyMinSoC = val
        }
        if let val = firstDouble(in: dict, keys: [
            "last_value_TotalOperatingTime", "TotalOperatingTime"
        ]) {
            totalOperatingHours = val
        }

        if manufacturerName == nil {
            manufacturerName = firstString(in: dict, keys: [
                "Manufacturer", "BatteryManufacturer", "manufacturer", "last_value_Manufacturer"
            ])
        }
        if batterySerialNumber == nil {
            batterySerialNumber = firstString(in: dict, keys: [
                "BatterySerialNumber", "Serial", "SerialNumber", "last_value_BatterySerialNumber"
            ])
        }
    }

    mutating func ingestRawTextRegex(_ text: String) {
        if nominalChargeCapacitymAh == nil {
            nominalChargeCapacitymAh = matchInt(
                in: text,
                pattern: #""(?:last_value_)?NominalChargeCapacity"\s*:\s*(\d+)"#
            )
        }
        if appleRawMaxCapacitymAh == nil {
            appleRawMaxCapacitymAh = matchInt(
                in: text,
                pattern: #""(?:last_value_)?AppleRawMaxCapacity"\s*:\s*(\d+)"#
            )
        }
        if appleReportedMaxPercent == nil {
            appleReportedMaxPercent = matchInt(
                in: text,
                pattern: #""(?:last_value_)?MaximumCapacityPercent"\s*:\s*(\d+)"#
            )
        }
        if cycleCount == nil {
            cycleCount = matchInt(
                in: text,
                pattern: #""(?:last_value_)?CycleCount"\s*:\s*(\d+)"#
            )
        }
        if designCapacitymAh == nil {
            designCapacitymAh = matchInt(
                in: text,
                pattern: #""(?:last_value_)?DesignCapacity"\s*:\s*(\d+)"#
            )
        }
        if averageTemperatureC == nil,
           let temp = matchDouble(
               in: text,
               pattern: #""(?:last_value_)?AverageTemperature"\s*:\s*([0-9]+(?:\.[0-9]+)?)"#
           ) {
            averageTemperatureC = AnalyticsParser.normalizeTemperatureC(temp)
        }
    }

    func buildReport(
        fileName: String?,
        manufacturerSource: BatteryManufacturerResult.Source
    ) -> BatteryHealthReport {
        let resolvedModelId = deviceIdentifier ?? fallbackDevice.identifier
        let specFromModel = DeviceCatalog.lookup(identifier: resolvedModelId) ?? fallbackDevice
        let resolvedDesign = designCapacitymAh ?? specFromModel.designCapacitymAh

        let resolvedNominal: Int
        if let nominal = nominalChargeCapacitymAh {
            resolvedNominal = nominal
        } else if let raw = appleRawMaxCapacitymAh {
            resolvedNominal = raw
        } else if let pct = appleReportedMaxPercent {
            resolvedNominal = Int((Double(resolvedDesign) * Double(pct) / 100.0).rounded())
        } else {
            resolvedNominal = resolvedDesign
        }

        let manufacturerResult = BatteryManufacturerDecoder.decode(
            manufacturerName: manufacturerName,
            serialNumber: batterySerialNumber,
            source: manufacturerSource
        )

        return BatteryHealthReport(
            parsedAt: Date(),
            analyticsTimestamp: analyticsTimestamp,
            deviceIdentifier: resolvedModelId,
            designCapacitymAh: resolvedDesign,
            nominalChargeCapacitymAh: resolvedNominal,
            appleRawMaxCapacitymAh: appleRawMaxCapacitymAh,
            appleReportedMaxPercent: appleReportedMaxPercent,
            cycleCount: cycleCount ?? 0,
            maximumFCCmAh: maximumFCCmAh,
            minimumFCCmAh: minimumFCCmAh,
            averageTemperatureC: averageTemperatureC,
            maximumTemperatureC: maximumTemperatureC,
            minimumTemperatureC: minimumTemperatureC,
            dailyMaxSoC: dailyMaxSoC,
            dailyMinSoC: dailyMinSoC,
            totalOperatingHours: totalOperatingHours,
            osVersion: osVersion,
            manufacturerResult: manufacturerResult,
            sourceFileName: fileName,
            isSampleData: false
        )
    }

    private func firstString(in dict: [String: Any], keys: [String]) -> String? {
        for key in keys {
            if let value = dict[key] as? String {
                let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
                if !trimmed.isEmpty {
                    return trimmed
                }
            }
        }
        return nil
    }

    private func firstInt(in dict: [String: Any], keys: [String]) -> Int? {
        for key in keys {
            if let intVal = dict[key] as? Int {
                return intVal
            }
            if let doubleVal = dict[key] as? Double {
                return Int(doubleVal.rounded())
            }
            if let strVal = dict[key] as? String, let parsed = Int(strVal) {
                return parsed
            }
        }
        return nil
    }

    private func firstDouble(in dict: [String: Any], keys: [String]) -> Double? {
        for key in keys {
            if let doubleVal = dict[key] as? Double {
                return doubleVal
            }
            if let intVal = dict[key] as? Int {
                return Double(intVal)
            }
            if let strVal = dict[key] as? String, let parsed = Double(strVal) {
                return parsed
            }
        }
        return nil
    }

    private func matchInt(in text: String, pattern: String) -> Int? {
        guard let regex = try? NSRegularExpression(pattern: pattern),
              let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
              let range = Range(match.range(at: 1), in: text) else {
            return nil
        }
        return Int(text[range])
    }

    private func matchDouble(in text: String, pattern: String) -> Double? {
        guard let regex = try? NSRegularExpression(pattern: pattern),
              let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
              let range = Range(match.range(at: 1), in: text) else {
            return nil
        }
        return Double(text[range])
    }

    private func parseDate(_ string: String) -> Date? {
        let iso = ISO8601DateFormatter()
        iso.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = iso.date(from: string) {
            return date
        }
        iso.formatOptions = [.withInternetDateTime]
        if let date = iso.date(from: string) {
            return date
        }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        for format in [
            "yyyy-MM-dd HH:mm:ss.SS Z",
            "yyyy-MM-dd HH:mm:ss Z",
            "yyyy-MM-dd'T'HH:mm:ssZ"
        ] {
            formatter.dateFormat = format
            if let date = formatter.date(from: string) {
                return date
            }
        }
        return nil
    }
}
