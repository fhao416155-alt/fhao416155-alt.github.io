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

    enum CurrentLocationResult {
        case prefecture(String)
        case outsideJapan
        case unavailable
    }

    /// Live visits use the same reverse geocoding as photos, but never guess a prefecture overseas or offline.
    static func resolveCurrentLocation(latitude: Double, longitude: Double) async -> CurrentLocationResult {
        guard CLLocationCoordinate2DIsValid(CLLocationCoordinate2D(latitude: latitude, longitude: longitude)) else {
            return .unavailable
        }
        let place = await reverseGeocode(latitude: latitude, longitude: longitude)
        guard let country = place.country else { return .unavailable }
        guard country == "JP" else { return .outsideJapan }
        guard let code = place.code else { return .unavailable }
        return .prefecture(code)
    }

    private static func reverseGeocode(latitude: Double, longitude: Double) async -> (code: String?, city: String, spot: String, country: String?) {
        let location = CLLocation(latitude: latitude, longitude: longitude)
        let geocoder = CLGeocoder()
        return await withCheckedContinuation { continuation in
            geocoder.reverseGeocodeLocation(location, preferredLocale: Locale(identifier: "ja_JP")) { marks, _ in
                let mark = marks?.first
                let code = PrefectureMatcher.match(administrativeArea: mark?.administrativeArea)
                    ?? PrefectureMatcher.match(administrativeArea: mark?.subAdministrativeArea)
                continuation.resume(returning: (code, mark?.locality ?? "", mark?.name ?? mark?.thoroughfare ?? "", mark?.isoCountryCode))
            }
        }
    }
}
