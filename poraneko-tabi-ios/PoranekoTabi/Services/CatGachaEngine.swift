import CoreLocation
import Foundation

/// 「小猫抽签」加权规则：周边 + 没去过 优先。
enum CatGachaEngine {
    /// 参考县本身 + 相邻县 + 同一大区（JapanRegion）= 周边旅游圈。
    static func isNearby(spotPrefecture spotCode: String, base baseCode: String) -> Bool {
        if spotCode == baseCode { return true }
        if neighbors[baseCode]?.contains(spotCode) == true { return true }
        if let a = PrefectureCatalog.prefecture(code: spotCode)?.region,
           let b = PrefectureCatalog.prefecture(code: baseCode)?.region,
           a == b {
            return true
        }
        return false
    }

    /// 相邻县（含跨海大桥 / 关门海峡 / 青函方向的近邻）+ 常见周末周边游延伸。
    static let neighbors: [String: Set<String>] = [
        "JP-01": ["JP-02"],
        "JP-02": ["JP-01", "JP-03", "JP-05"],
        "JP-03": ["JP-02", "JP-04", "JP-05"],
        "JP-04": ["JP-03", "JP-05", "JP-06", "JP-07"],
        "JP-05": ["JP-02", "JP-03", "JP-04", "JP-06"],
        "JP-06": ["JP-04", "JP-05", "JP-07", "JP-15"],
        "JP-07": ["JP-04", "JP-06", "JP-08", "JP-09", "JP-10", "JP-15"],
        "JP-08": ["JP-07", "JP-09", "JP-11", "JP-12"],
        "JP-09": ["JP-07", "JP-08", "JP-10", "JP-11"],
        "JP-10": ["JP-07", "JP-09", "JP-11", "JP-15", "JP-20"],
        "JP-11": ["JP-08", "JP-09", "JP-10", "JP-12", "JP-13", "JP-19", "JP-20"],
        "JP-12": ["JP-08", "JP-11", "JP-13"],
        "JP-13": ["JP-11", "JP-12", "JP-14", "JP-19", "JP-22"],
        "JP-14": ["JP-13", "JP-19", "JP-22"],
        "JP-15": ["JP-06", "JP-07", "JP-10", "JP-16", "JP-20"],
        "JP-16": ["JP-15", "JP-17", "JP-20", "JP-21"],
        "JP-17": ["JP-16", "JP-18", "JP-21"],
        "JP-18": ["JP-17", "JP-21", "JP-25", "JP-26"],
        "JP-19": ["JP-11", "JP-13", "JP-14", "JP-20", "JP-22"],
        "JP-20": ["JP-10", "JP-11", "JP-15", "JP-16", "JP-19", "JP-21", "JP-22", "JP-23"],
        "JP-21": ["JP-16", "JP-17", "JP-18", "JP-20", "JP-23", "JP-24", "JP-25"],
        "JP-22": ["JP-13", "JP-14", "JP-19", "JP-20", "JP-23"],
        "JP-23": ["JP-20", "JP-21", "JP-22", "JP-24"],
        "JP-24": ["JP-21", "JP-23", "JP-25", "JP-26", "JP-29", "JP-30"],
        "JP-25": ["JP-18", "JP-21", "JP-24", "JP-26"],
        "JP-26": ["JP-18", "JP-24", "JP-25", "JP-27", "JP-28", "JP-29"],
        "JP-27": ["JP-26", "JP-28", "JP-29", "JP-30", "JP-25"],
        "JP-28": ["JP-26", "JP-27", "JP-30", "JP-31", "JP-33", "JP-36", "JP-37"],
        "JP-29": ["JP-24", "JP-26", "JP-27", "JP-30"],
        "JP-30": ["JP-24", "JP-27", "JP-28", "JP-29"],
        "JP-31": ["JP-28", "JP-32", "JP-33"],
        "JP-32": ["JP-31", "JP-34", "JP-35"],
        "JP-33": ["JP-28", "JP-31", "JP-34", "JP-37"],
        "JP-34": ["JP-32", "JP-33", "JP-35", "JP-38"],
        "JP-35": ["JP-32", "JP-34", "JP-40"],
        "JP-36": ["JP-28", "JP-37", "JP-39"],
        "JP-37": ["JP-28", "JP-33", "JP-36", "JP-38"],
        "JP-38": ["JP-34", "JP-37", "JP-39"],
        "JP-39": ["JP-36", "JP-38"],
        "JP-40": ["JP-35", "JP-41", "JP-43", "JP-44"],
        "JP-41": ["JP-40", "JP-42"],
        "JP-42": ["JP-41", "JP-40"],
        "JP-43": ["JP-40", "JP-41", "JP-44", "JP-45", "JP-46"],
        "JP-44": ["JP-40", "JP-43"],
        "JP-45": ["JP-43", "JP-46"],
        "JP-46": ["JP-43", "JP-45"],
        "JP-47": []
    ]

    struct Context {
        /// 周边参考县；nil 表示无法确定（退化为「没去过优先」）。
        var basePrefectureCode: String?
        /// 用户是否手动选了某个特定地区。
        var regionFiltered: Bool
        var visitedSpotIDs: Set<String>
        var litPrefectureCodes: Set<String>
    }

    enum Tag: Equatable {
        case nearbyUnvisited
        case farUnvisited
    }

    static func weight(for spot: TravelSpot, context: Context) -> Double {
        let visited = context.visitedSpotIDs.contains(spot.id)
        // 手动选了特定地区，或没有周边参考县：只按「没去过优先」。
        if context.regionFiltered || context.basePrefectureCode == nil {
            return visited ? 0.3 : 6.0
        }
        let nearby = isNearby(spotPrefecture: spot.prefectureCode, base: context.basePrefectureCode!)
        if nearby {
            if visited { return 0.4 }
            return context.litPrefectureCodes.contains(spot.prefectureCode) ? 6.0 : 7.0
        }
        return visited ? 0.15 : 2.0
    }

    static func tag(for spot: TravelSpot, context: Context) -> Tag? {
        guard let base = context.basePrefectureCode else { return nil }
        guard !context.visitedSpotIDs.contains(spot.id) else { return nil }
        return isNearby(spotPrefecture: spot.prefectureCode, base: base) ? .nearbyUnvisited : .farUnvisited
    }

    /// 加权随机；候选 > 1 时排除上一张，避免连续重复。
    static func draw(from pool: [TravelSpot], previousID: String?, context: Context) -> TravelSpot? {
        // 所有抽签入口只允许使用知名景点清单。
        let pool = pool.compactMap { candidate -> TravelSpot? in
            FamousGachaCatalog.byID[candidate.id]
        }
        guard !pool.isEmpty else { return nil }
        let candidates = pool.count > 1 ? pool.filter { $0.id != previousID } : pool
        let usable = candidates.isEmpty ? pool : candidates
        let weights = usable.map { max(weight(for: $0, context: context), 0.0001) }
        let total = weights.reduce(0, +)
        var roll = Double.random(in: 0..<total)
        for (spot, w) in zip(usable, weights) {
            roll -= w
            if roll < 0 { return spot }
        }
        return usable.last
    }


    /// 默认候选池（与 CatGachaSheet 筛选逻辑完全一致）。
    static func defaultPool(currentSeasonOnly: Bool = true, selectedRegion: SpotRegionGroup? = nil) -> [TravelSpot] {
        let filtered = FamousGachaCatalog.all.filter { spot in
            if let region = selectedRegion, spot.regionGroup != region {
                return false
            }
            if currentSeasonOnly {
                return spot.isCurrentlyInBestSeason || spot.seasons.contains(SpotSeason.current)
            }
            return true
        }
        if filtered.isEmpty && selectedRegion == nil {
            return FamousGachaCatalog.all
        }
        return filtered
    }

    /// 共享上下文构建：本机定位（已授权且在日本境内）→ 最近一条手帐所在县 → 无。
    @MainActor
    static func makeContext(
        store: LocalStore,
        devicePrefectureCode: String?,
        regionFiltered: Bool = false
    ) -> Context {
        let basePrefCode = devicePrefectureCode
            ?? store.entries.first(where: { $0.prefectureCode != nil })?.prefectureCode

        var visited = Set(store.spotCheckIns.keys)
        let entries = store.entries
        let contextSpots = FamousGachaCatalog.all + SpotCatalog.all.filter { FamousGachaCatalog.byID[$0.id] == nil }
        for spot in contextSpots where !visited.contains(spot.id) {
            let names = FamousGachaCatalog.wishlistNames(for: spot)
            let hitEntry = entries.contains { entry in
                guard entry.prefectureCode == spot.prefectureCode else { return false }
                let name = entry.spotName.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
                guard !name.isEmpty else { return false }
                return names.contains(name) || names.contains(where: { $0.count >= 2 && name.contains($0) })
            }
            if hitEntry {
                visited.insert(spot.id)
                continue
            }
            if let item = store.wishlistItem(for: spot), item.isVisited {
                visited.insert(spot.id)
            }
        }

        var lit = store.visitedPrefectureCodes
        for spot in SpotCatalog.all where store.isSpotCheckedIn(spot.id) {
            lit.insert(spot.prefectureCode)
        }

        return Context(
            basePrefectureCode: basePrefCode,
            regionFiltered: regionFiltered,
            visitedSpotIDs: visited,
            litPrefectureCodes: lit
        )
    }

    /// 日本本土大致范围（仅用于抽签周边参考的兜底判断，不影响照片归属逻辑）。
    static func isRoughlyInsideJapan(latitude: Double, longitude: Double) -> Bool {
        // 北海道 / 本州 / 四国 / 九州
        if latitude >= 30.9 && latitude <= 45.7 && longitude >= 129.3 && longitude <= 146.0 { return true }
        // 南西诸岛
        if latitude >= 24.0 && latitude < 30.9 && longitude >= 122.9 && longitude <= 131.4 { return true }
        return false
    }
}

/// 温和读取本机定位：只在用户「已经」授权定位时读取，绝不主动弹权限框。
@MainActor
final class CatGachaNearbyLocator: NSObject, ObservableObject, CLLocationManagerDelegate {
    /// 本机定位确实在日本境内时对应的县；否则 nil。
    @Published private(set) var devicePrefectureCode: String?
    /// 定位判断是否已经结束（未授权也算结束）。
    @Published private(set) var isResolved = false

    private let manager = CLLocationManager()
    private var started = false

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyKilometer
    }

    func startIfAlreadyAuthorized() {
        guard !started else { return }
        started = true
        switch manager.authorizationStatus {
        case .authorizedWhenInUse, .authorizedAlways:
            if let cached = manager.location, abs(cached.timestamp.timeIntervalSinceNow) < 6 * 3600 {
                resolve(cached)
            } else {
                manager.requestLocation()
                // 防止定位迟迟不回调：超时后按兜底规则走。
                Task { [weak self] in
                    try? await Task.sleep(nanoseconds: 2_500_000_000)
                    guard let self, !self.isResolved else { return }
                    self.isResolved = true
                }
            }
        default:
            isResolved = true
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let location = locations.last else { return }
        Task { @MainActor in self.resolve(location) }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        Task { @MainActor in self.isResolved = true }
    }

    private func resolve(_ location: CLLocation) {
        let lat = location.coordinate.latitude
        let lon = location.coordinate.longitude
        Task { [weak self] in
            let code = await Self.japanesePrefecture(latitude: lat, longitude: lon)
            guard let self else { return }
            self.devicePrefectureCode = code
            self.isResolved = true
        }
    }

    /// 只在坐标确实属于日本时返回县代码；海外一律 nil。
    private static func japanesePrefecture(latitude: Double, longitude: Double) async -> String? {
        let location = CLLocation(latitude: latitude, longitude: longitude)
        if let marks = try? await CLGeocoder().reverseGeocodeLocation(location), let mark = marks.first {
            guard mark.isoCountryCode == "JP" else { return nil }
            return PrefectureMatcher.match(administrativeArea: mark.administrativeArea)
                ?? PrefectureMatcher.nearest(latitude: latitude, longitude: longitude)?.code
        }
        // 反查失败（如离线）时，只接受明显位于日本范围内的坐标。
        guard CatGachaEngine.isRoughlyInsideJapan(latitude: latitude, longitude: longitude) else { return nil }
        return PrefectureMatcher.nearest(latitude: latitude, longitude: longitude)?.code
    }
}
