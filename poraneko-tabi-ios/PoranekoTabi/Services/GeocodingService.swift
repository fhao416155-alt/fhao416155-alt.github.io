import CoreLocation
import Foundation

struct ResolvedPlace: Equatable {
    var prefectureCode: String?
    var city: String
    var spotName: String
}

enum GeocodingService {
    /// Prefers Apple's CLGeocoder for city and spot names, and always has an offline centroid fallback.
    static func resolve(latitude: Double, longitude: Double) async -> ResolvedPlace {
        let offline = PrefectureMatcher.nearest(latitude: latitude, longitude: longitude)?.code
        let geocoded = await reverseGeocode(latitude: latitude, longitude: longitude)
        return ResolvedPlace(
            prefectureCode: geocoded.code ?? offline,
            city: geocoded.city,
            spotName: geocoded.spot
        )
    }

    private static func reverseGeocode(latitude: Double, longitude: Double) async -> (code: String?, city: String, spot: String) {
        let location = CLLocation(latitude: latitude, longitude: longitude)
        let geocoder = CLGeocoder()
        return await withCheckedContinuation { continuation in
            geocoder.reverseGeocodeLocation(location, preferredLocale: Locale(identifier: "ja_JP")) { marks, _ in
                let mark = marks?.first
                let code = PrefectureMatcher.match(administrativeArea: mark?.administrativeArea)
                    ?? PrefectureMatcher.match(administrativeArea: mark?.subAdministrativeArea)
                continuation.resume(returning: (code, mark?.locality ?? "", mark?.name ?? mark?.thoroughfare ?? ""))
            }
        }
    }
}
