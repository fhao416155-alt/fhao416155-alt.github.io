import Foundation

enum PrefectureMatcher {
    static func match(administrativeArea: String?) -> String? {
        guard let raw = administrativeArea?.trimmingCharacters(in: .whitespacesAndNewlines), !raw.isEmpty else {
            return nil
        }
        let japanese = normalizeJA(raw)
        if let hit = PrefectureCatalog.all.first(where: { japaneseKeys(for: $0.nameJA).contains(japanese) }) {
            return hit.code
        }
        let english = normalizeEN(raw)
        if let hit = PrefectureCatalog.all.first(where: { normalizeEN($0.nameEN) == english }) {
            return hit.code
        }
        return nil
    }

    static func nearest(latitude: Double, longitude: Double) -> Prefecture? {
        PrefectureCatalog.all.min { lhs, rhs in
            haversine(latitude, longitude, lhs.latitude, lhs.longitude)
                < haversine(latitude, longitude, rhs.latitude, rhs.longitude)
        }
    }

    static func shortJapaneseName(_ nameJA: String) -> String {
        normalizeJA(nameJA)
    }

    static func normalizeJA(_ raw: String) -> String {
        var value = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if value.hasSuffix("市") || value.hasSuffix("県") || value.hasSuffix("府") {
            value = String(value.dropLast())
        }
        if value == "東京都" {
            value = "東京"
        }
        return value
    }

    static func normalizeEN(_ raw: String) -> String {
        var value = raw.folding(
            options: [.diacriticInsensitive, .caseInsensitive, .widthInsensitive],
            locale: Locale(identifier: "en_US_POSIX")
        )
        value = value.replacingOccurrences(of: " ", with: "")
        for suffix in ["prefecture", "metropolis"] where value.hasSuffix(suffix) {
            value = String(value.dropLast(suffix.count))
        }
        return value
    }

    static func japaneseKeys(for nameJA: String) -> [String] {
        switch nameJA {
        case "北海道":
            return [nameJA]
        case "東京都":
            return [nameJA, "東京"]
        case "京都府":
            return [nameJA, "京都"]
        case "大阪府":
            return [nameJA, "大阪"]
        default:
            if nameJA.hasSuffix("県") {
                return [nameJA, String(nameJA.dropLast())]
            }
            return [nameJA]
        }
    }

    static func haversine(_ lat1: Double, _ lon1: Double, _ lat2: Double, _ lon2: Double) -> Double {
        let earth = 6_371_000.0
        let phi1 = lat1 * .pi / 180
        let phi2 = lat2 * .pi / 180
        let dPhi = (lat2 - lat1) * .pi / 180
        let dLambda = (lon2 - lon1) * .pi / 180
        let a = sin(dPhi / 2) * sin(dPhi / 2)
            + cos(phi1) * cos(phi2) * sin(dLambda / 2) * sin(dLambda / 2)
        return 2 * earth * atan2(sqrt(a), sqrt(1 - a))
    }
}
