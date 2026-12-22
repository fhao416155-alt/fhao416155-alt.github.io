import CoreLocation
import Foundation
import UIKit

/// One real campsite from OpenStreetMap (ODbL). Nothing here is invented:
/// fields missing in the source stay empty and are simply not shown.
struct Campsite: Identifiable, Hashable, Decodable {
    let id: String
    let name: String
    let nameEN: String?
    let pref: String
    let lat: Double
    let lon: Double
    let web: String?
    /// Confirmed online booking page for this campsite (never invented).
    let book: String?
    let phone: String?
    /// Municipality from OSM admin boundaries (admin_level 7, plus ward for designated cities).
    let city: String?
    let cityEN: String?
    /// Bundled Wikimedia Commons photo file name (without extension), if a licensed real photo exists.
    let photo: String?
    /// tourism=caravan_site (RV / auto camp).
    let rv: Int?

    var coordinate: CLLocationCoordinate2D { CLLocationCoordinate2D(latitude: lat, longitude: lon) }

    var prefecture: Prefecture? { PrefectureCatalog.prefecture(code: pref) }

    /// "東京都 · 大田区" style location line.
    var locationLine: String {
        let prefName = prefecture?.localizedName ?? pref
        let cityName: String? = AppLanguage.isEnglish ? ((cityEN?.isEmpty == false) ? cityEN : city) : city
        guard let cityName, !cityName.isEmpty else { return prefName }
        return prefName + AppLanguage.placeSeparator + cityName
    }

    /// Japanese/Chinese show the Japanese map name; English shows the English name when OSM has one.
    var displayName: String {
        if AppLanguage.isEnglish, let nameEN, !nameEN.isEmpty { return nameEN }
        return name
    }

    var websiteURL: URL? {
        guard let web, let url = URL(string: web), url.scheme?.hasPrefix("http") == true else { return nil }
        return url
    }

    /// Online booking page when verified; otherwise the official site.
    /// Remaining camps always have a real site — never open a Google search.
    var bookingPageURL: URL? {
        if let book, let url = URL(string: book), url.scheme?.hasPrefix("http") == true { return url }
        return websiteURL
    }

    var bookingURL: URL {
        bookingPageURL ?? websiteURL!
    }

    var bookingGoesToOwnSite: Bool { true }

    var appleMapsURL: URL? {
        var comps = URLComponents(string: "https://maps.apple.com/")
        comps?.queryItems = [
            URLQueryItem(name: "ll", value: "\(lat),\(lon)"),
            URLQueryItem(name: "q", value: name)
        ]
        return comps?.url
    }

    func distanceMeters(from location: CLLocation) -> CLLocationDistance {
        CLLocation(latitude: lat, longitude: lon).distance(from: location)
    }
}

private struct CampsiteFile: Decodable {
    let camps: [Campsite]
}

enum CampsiteCatalog {
    static let all: [Campsite] = {
        guard let url = Bundle.main.url(forResource: "japan_campsites", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let file = try? JSONDecoder().decode(CampsiteFile.self, from: data) else {
            return []
        }
        return file.camps
    }()

    static func camps(inPrefecture code: String) -> [Campsite] {
        all.filter { $0.pref == code }
    }

    static func count(inPrefecture code: String) -> Int {
        all.reduce(0) { $0 + ($1.pref == code ? 1 : 0) }
    }

    static func nearest(to location: CLLocation, limit: Int = 60) -> [(camp: Campsite, meters: CLLocationDistance)] {
        all.map { ($0, $0.distanceMeters(from: location)) }
            .sorted { $0.1 < $1.1 }
            .prefix(limit)
            .map { (camp: $0.0, meters: $0.1) }
    }

    static func search(_ query: String, in list: [Campsite]) -> [Campsite] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return list }
        return list.filter {
            $0.name.localizedCaseInsensitiveContains(q) || ($0.nameEN?.localizedCaseInsensitiveContains(q) ?? false)
        }
    }
}

/// Bundled, license-checked campsite photos (Wikimedia Commons). Missing photo -> nil, caller draws the placeholder.
enum CampsitePhotoLoader {
    private static let cache: NSCache<NSString, UIImage> = {
        let c = NSCache<NSString, UIImage>()
        c.countLimit = 40
        return c
    }()

    static func photo(for camp: Campsite) -> UIImage? {
        guard let name = camp.photo else { return nil }
        if let hit = cache.object(forKey: name as NSString) { return hit }
        let url = Bundle.main.url(forResource: name, withExtension: "jpg", subdirectory: "CampPhotos")
            ?? Bundle.main.url(forResource: name, withExtension: "jpg")
        guard let url, let image = UIImage(contentsOfFile: url.path) else { return nil }
        cache.setObject(image, forKey: name as NSString)
        return image
    }

    struct Credit: Decodable {
        let camp: String
        let file: String
        let author: String
        let license: String
        let licenseURL: String?
        let page: String
    }

    static let credits: [String: Credit] = {
        guard let url = Bundle.main.url(forResource: "camp_photo_credits", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let list = try? JSONDecoder().decode([Credit].self, from: data) else { return [:] }
        return Dictionary(uniqueKeysWithValues: list.map { ($0.camp, $0) })
    }()
}
