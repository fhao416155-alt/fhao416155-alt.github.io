import Foundation
import ImageIO

enum EXIFParser {
    struct PhotoMetadata: Equatable {
        var dateTimeOriginal: Date?
        var latitude: Double?
        var longitude: Double?
        var orientation: CGImagePropertyOrientation
    }

    static func parse(properties: [String: Any]) -> PhotoMetadata {
        let exif = dictionary(properties, keys: [kCGImagePropertyExifDictionary as String, "{Exif}"])
        let gps = dictionary(properties, keys: [kCGImagePropertyGPSDictionary as String, "{GPS}"])
        let tiff = dictionary(properties, keys: [kCGImagePropertyTIFFDictionary as String, "{TIFF}"])

        let dateString = string(exif, keys: [kCGImagePropertyExifDateTimeOriginal as String, "DateTimeOriginal"])
            ?? string(tiff, keys: [kCGImagePropertyTIFFDateTime as String, "DateTime"])
        let orientationRaw = int(properties, keys: [kCGImagePropertyOrientation as String, "Orientation"]) ?? 1
        let orientation = CGImagePropertyOrientation(rawValue: UInt32(orientationRaw)) ?? .up

        return PhotoMetadata(
            dateTimeOriginal: dateString.flatMap(EXIFDate.parse),
            latitude: signedCoordinate(
                value: gps?[kCGImagePropertyGPSLatitude as String] ?? gps?["Latitude"],
                reference: gps?[kCGImagePropertyGPSLatitudeRef as String] ?? gps?["LatitudeRef"]
            ),
            longitude: signedCoordinate(
                value: gps?[kCGImagePropertyGPSLongitude as String] ?? gps?["Longitude"],
                reference: gps?[kCGImagePropertyGPSLongitudeRef as String] ?? gps?["LongitudeRef"]
            ),
            orientation: orientation
        )
    }

    static func parse(imageData: Data) -> PhotoMetadata? {
        guard let source = CGImageSourceCreateWithData(imageData as CFData, nil),
              let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [String: Any] else {
            return nil
        }
        return parse(properties: properties)
    }

    static func signedCoordinate(value: Any?, reference: Any?) -> Double? {
        guard let magnitude = doubleValue(value) else { return nil }
        let ref = (reference as? String)?.uppercased() ?? ""
        if ref == "S" || ref == "W" {
            return -abs(magnitude)
        }
        return abs(magnitude)
    }

    static func doubleValue(_ value: Any?) -> Double? {
        switch value {
        case let number as NSNumber:
            return number.doubleValue
        case let text as String:
            return Double(text)
        case let parts as [Any]:
            let numbers = parts.compactMap { doubleValue($0) }
            guard numbers.count == 3 else { return nil }
            return numbers[0] + numbers[1] / 60 + numbers[2] / 3600
        default:
            return nil
        }
    }

    private static func dictionary(_ properties: [String: Any], keys: [String]) -> [String: Any]? {
        for key in keys {
            if let dict = properties[key] as? [String: Any] {
                return dict
            }
        }
        return nil
    }

    private static func string(_ dictionary: [String: Any]?, keys: [String]) -> String? {
        guard let dictionary else { return nil }
        for key in keys {
            if let value = dictionary[key] as? String, !value.isEmpty {
                return value
            }
        }
        return nil
    }

    private static func int(_ properties: [String: Any], keys: [String]) -> Int? {
        for key in keys {
            if let number = properties[key] as? Int {
                return number
            }
            if let number = properties[key] as? NSNumber {
                return number.intValue
            }
        }
        return nil
    }
}

enum EXIFDate {
    static func parse(_ string: String) -> Date? {
        let trimmed = string.trimmingCharacters(in: .whitespacesAndNewlines)
        let withoutFraction: String
        if let dot = trimmed.firstIndex(of: ".") {
            withoutFraction = String(trimmed[..<dot])
        } else {
            withoutFraction = trimmed
        }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone.current
        for format in ["yyyy:MM:dd HH:mm:ss", "yyyy-MM-dd'T'HH:mm:ss", "yyyy:MM:dd", "yyyy-MM-dd"] {
            formatter.dateFormat = format
            if let date = formatter.date(from: withoutFraction) {
                return date
            }
        }
        return nil
    }

    static func dayString(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone.current
        formatter.dateFormat = "yyyy.MM.dd"
        return formatter.string(from: date)
    }
}
