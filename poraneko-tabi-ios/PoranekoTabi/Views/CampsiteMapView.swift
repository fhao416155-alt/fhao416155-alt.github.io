import CoreLocation
import MapKit
import SwiftUI
import UIKit

// MARK: - T-72 nearby tab: Apple Maps (MapKit) with campsite pins + clustering

/// Zooms / pans the embedded MKMapView from the overlay buttons.
@MainActor
final class CampMapController: ObservableObject {
    weak var mapView: MKMapView?

    static let japanRegion = MKCoordinateRegion(
        center: CLLocationCoordinate2D(latitude: 37.6, longitude: 137.5),
        span: MKCoordinateSpan(latitudeDelta: 16.5, longitudeDelta: 14.5)
    )

    /// Opening the nearby map shows the area around the user (boss 2026-12-23),
    /// about the same scale as the old zoomed Osaka map. Pinch out still reaches all of Japan.
    static let nearbySpanDegrees: CLLocationDegrees = 0.36
    /// Used until a location is known, or when location is off.
    static let osakaFallback = CLLocationCoordinate2D(latitude: 34.6937, longitude: 135.5023)

    static func nearbyRegion(around center: CLLocationCoordinate2D) -> MKCoordinateRegion {
        MKCoordinateRegion(
            center: center,
            span: MKCoordinateSpan(latitudeDelta: nearbySpanDegrees, longitudeDelta: nearbySpanDegrees)
        )
    }

    func zoom(factor: Double) {
        guard let map = mapView else { return }
        var region = map.region
        region.span.latitudeDelta = min(40, max(0.002, region.span.latitudeDelta / factor))
        region.span.longitudeDelta = min(40, max(0.002, region.span.longitudeDelta / factor))
        map.setRegion(region, animated: true)
    }

    func centerOn(_ coordinate: CLLocationCoordinate2D, spanDegrees: CLLocationDegrees = CampMapController.nearbySpanDegrees) {
        guard let map = mapView else { return }
        let region = MKCoordinateRegion(
            center: coordinate,
            span: MKCoordinateSpan(latitudeDelta: spanDegrees, longitudeDelta: spanDegrees)
        )
        map.setRegion(region, animated: true)
    }

    func resetJapan() {
        mapView?.setRegion(Self.japanRegion, animated: true)
    }
}

final class CampPinAnnotation: NSObject, MKAnnotation {
    let camp: Campsite
    dynamic var coordinate: CLLocationCoordinate2D
    var title: String? { camp.displayName }
    var subtitle: String? { camp.locationLine }

    init(camp: Campsite) {
        self.camp = camp
        self.coordinate = camp.coordinate
        super.init()
    }
}

final class UserDotAnnotation: NSObject, MKAnnotation {
    dynamic var coordinate: CLLocationCoordinate2D
    var title: String?

    init(coordinate: CLLocationCoordinate2D, title: String?) {
        self.coordinate = coordinate
        self.title = title
        super.init()
    }
}

/// MKMapView with every campsite as an annotation; MapKit clusters nearby pins when zoomed out.
struct CampMapKitRepresentable: UIViewRepresentable {
    var userLocation: CLLocation?
    var controller: CampMapController
    var onOpen: (Campsite) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(onOpen: onOpen) }

    func makeUIView(context: Context) -> MKMapView {
        let map = MKMapView(frame: .zero)
        map.delegate = context.coordinator
        map.mapType = .standard
        map.isRotateEnabled = false
        map.isPitchEnabled = false
        map.showsCompass = false
        map.showsTraffic = false
        map.showsBuildings = true
        map.pointOfInterestFilter = .includingAll
        map.showsUserLocation = false
        map.isZoomEnabled = true
        map.isScrollEnabled = true
        let start = userLocation?.coordinate ?? CampMapController.osakaFallback
        map.setRegion(CampMapController.nearbyRegion(around: start), animated: false)
        context.coordinator.centeredOn = userLocation?.coordinate
        map.register(CampPinAnnotationView.self, forAnnotationViewWithReuseIdentifier: CampPinAnnotationView.reuseId)
        map.register(CampClusterAnnotationView.self, forAnnotationViewWithReuseIdentifier: CampClusterAnnotationView.reuseId)
        map.register(UserDotAnnotationView.self, forAnnotationViewWithReuseIdentifier: UserDotAnnotationView.reuseId)

        // Load all camps once — MapKit clustering keeps 4k+ pins responsive.
        let pins = CampsiteCatalog.all.map(CampPinAnnotation.init(camp:))
        map.addAnnotations(pins)

        context.coordinator.controller = controller
        controller.mapView = map
        return map
    }

    func updateUIView(_ map: MKMapView, context: Context) {
        context.coordinator.onOpen = onOpen
        context.coordinator.controller = controller
        controller.mapView = map

        let existing = map.annotations.compactMap { $0 as? UserDotAnnotation }
        if let userLocation {
            if let dot = existing.first {
                if abs(dot.coordinate.latitude - userLocation.coordinate.latitude) > 0.00001
                    || abs(dot.coordinate.longitude - userLocation.coordinate.longitude) > 0.00001 {
                    dot.coordinate = userLocation.coordinate
                }
                dot.title = L10n.campsMapYouAreHere
            } else {
                map.addAnnotation(UserDotAnnotation(
                    coordinate: userLocation.coordinate,
                    title: L10n.campsMapYouAreHere
                ))
            }
        } else if !existing.isEmpty {
            map.removeAnnotations(existing)
        }

        // Location usually arrives after the map is created: center on it once,
        // unless the user already pinched or dragged the map.
        if let coordinate = userLocation?.coordinate,
           !context.coordinator.userMovedMap,
           context.coordinator.centeredOn.map({ abs($0.latitude - coordinate.latitude) > 0.00001
               || abs($0.longitude - coordinate.longitude) > 0.00001 }) ?? true {
            context.coordinator.centeredOn = coordinate
            map.setRegion(CampMapController.nearbyRegion(around: coordinate), animated: false)
        }
    }

    final class Coordinator: NSObject, MKMapViewDelegate {
        var onOpen: (Campsite) -> Void
        weak var controller: CampMapController?
        /// Last coordinate the map was auto-centered on.
        var centeredOn: CLLocationCoordinate2D?
        /// True once the user pinched or dragged, so we never yank the map back.
        var userMovedMap = false

        func mapView(_ mapView: MKMapView, regionWillChangeAnimated animated: Bool) {
            let gestures = mapView.subviews.first?.gestureRecognizers ?? mapView.gestureRecognizers ?? []
            if gestures.contains(where: { $0.state == .began || $0.state == .changed || $0.state == .ended }) {
                userMovedMap = true
            }
        }

        init(onOpen: @escaping (Campsite) -> Void) {
            self.onOpen = onOpen
        }

        func mapView(_ mapView: MKMapView, viewFor annotation: MKAnnotation) -> MKAnnotationView? {
            if annotation is MKUserLocation { return nil }
            if annotation is UserDotAnnotation {
                let view = mapView.dequeueReusableAnnotationView(
                    withIdentifier: UserDotAnnotationView.reuseId,
                    for: annotation
                ) as! UserDotAnnotationView
                view.configure()
                return view
            }
            if let cluster = annotation as? MKClusterAnnotation {
                let view = mapView.dequeueReusableAnnotationView(
                    withIdentifier: CampClusterAnnotationView.reuseId,
                    for: annotation
                ) as! CampClusterAnnotationView
                view.configure(count: cluster.memberAnnotations.count)
                return view
            }
            if annotation is CampPinAnnotation {
                let view = mapView.dequeueReusableAnnotationView(
                    withIdentifier: CampPinAnnotationView.reuseId,
                    for: annotation
                ) as! CampPinAnnotationView
                view.configure(showTitle: mapView.region.span.latitudeDelta < 0.55)
                return view
            }
            return nil
        }

        func mapView(_ mapView: MKMapView, didSelect view: MKAnnotationView) {
            defer { mapView.deselectAnnotation(view.annotation, animated: false) }
            if let cluster = view.annotation as? MKClusterAnnotation {
                let coords = cluster.memberAnnotations.map(\.coordinate)
                guard !coords.isEmpty else { return }
                let lats = coords.map(\.latitude)
                let lons = coords.map(\.longitude)
                let minLat = lats.min()!, maxLat = lats.max()!
                let minLon = lons.min()!, maxLon = lons.max()!
                var span = MKCoordinateSpan(
                    latitudeDelta: max(0.01, (maxLat - minLat) * 1.8),
                    longitudeDelta: max(0.01, (maxLon - minLon) * 1.8)
                )
                // Cap so a huge national cluster still zooms in meaningfully.
                span.latitudeDelta = min(span.latitudeDelta, mapView.region.span.latitudeDelta / 2.2)
                span.longitudeDelta = min(span.longitudeDelta, mapView.region.span.longitudeDelta / 2.2)
                let center = CLLocationCoordinate2D(
                    latitude: (minLat + maxLat) / 2,
                    longitude: (minLon + maxLon) / 2
                )
                mapView.setRegion(MKCoordinateRegion(center: center, span: span), animated: true)
                return
            }
            if let pin = view.annotation as? CampPinAnnotation {
                onOpen(pin.camp)
            }
        }

        func mapView(_ mapView: MKMapView, regionDidChangeAnimated animated: Bool) {
            // Refresh title visibility on single pins when zoom crosses the threshold.
            let show = mapView.region.span.latitudeDelta < 0.55
            for ann in mapView.annotations {
                guard let pin = ann as? CampPinAnnotation,
                      let view = mapView.view(for: pin) as? CampPinAnnotationView else { continue }
                view.configure(showTitle: show)
            }
        }
    }
}

// MARK: - Annotation views

final class CampPinAnnotationView: MKAnnotationView {
    static let reuseId = "camp.pin"
    private let label = UILabel()

    override init(annotation: MKAnnotation?, reuseIdentifier: String?) {
        super.init(annotation: annotation, reuseIdentifier: reuseIdentifier)
        clusteringIdentifier = "camp"
        canShowCallout = false
        centerOffset = CGPoint(x: 0, y: -14)
        label.font = .systemFont(ofSize: 10, weight: .bold)
        label.textColor = UIColor(red: 0.23, green: 0.16, blue: 0.10, alpha: 1)
        label.backgroundColor = UIColor.white.withAlphaComponent(0.88)
        label.layer.cornerRadius = 4
        label.clipsToBounds = true
        label.textAlignment = .center
        label.isHidden = true
        addSubview(label)
        image = Self.pinImage
        accessibilityTraits = .button
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func configure(showTitle: Bool) {
        clusteringIdentifier = "camp"
        displayPriority = .defaultHigh
        image = Self.pinImage
        if let pin = annotation as? CampPinAnnotation {
            accessibilityLabel = pin.camp.displayName
            accessibilityIdentifier = "camps.map.pin.\(pin.camp.id)"
            var name = pin.camp.displayName
            if name.count > 14 { name = String(name.prefix(13)) + "…" }
            label.text = " \(name) "
            label.sizeToFit()
            label.frame = CGRect(
                x: -label.bounds.width / 2,
                y: 6,
                width: label.bounds.width + 4,
                height: max(14, label.bounds.height)
            )
            label.isHidden = !showTitle
        }
    }

    private static let pinImage: UIImage = {
        let size = CGSize(width: 28, height: 34)
        let renderer = UIGraphicsImageRenderer(size: size)
        return renderer.image { ctx in
            let cg = ctx.cgContext
            let green = UIColor(red: 0.24, green: 0.43, blue: 0.28, alpha: 1)
            let orange = UIColor(red: 0.95, green: 0.63, blue: 0.29, alpha: 1)
            // tip
            cg.beginPath()
            cg.move(to: CGPoint(x: 8, y: 22))
            cg.addLine(to: CGPoint(x: 14, y: 33))
            cg.addLine(to: CGPoint(x: 20, y: 22))
            cg.closePath()
            green.setFill()
            cg.fillPath()
            // white circle
            let circle = CGRect(x: 2, y: 1, width: 24, height: 24)
            UIColor.white.setFill()
            cg.fillEllipse(in: circle)
            green.setStroke()
            cg.setLineWidth(2)
            cg.strokeEllipse(in: circle.insetBy(dx: 1, dy: 1))
            // tent
            cg.beginPath()
            cg.move(to: CGPoint(x: 14, y: 5))
            cg.addLine(to: CGPoint(x: 7, y: 19))
            cg.addLine(to: CGPoint(x: 21, y: 19))
            cg.closePath()
            orange.setFill()
            cg.fillPath()
        }
    }()
}

final class CampClusterAnnotationView: MKAnnotationView {
    static let reuseId = "camp.cluster"

    override init(annotation: MKAnnotation?, reuseIdentifier: String?) {
        super.init(annotation: annotation, reuseIdentifier: reuseIdentifier)
        displayPriority = .defaultHigh
        collisionMode = .circle
        centerOffset = .zero
        canShowCallout = false
        accessibilityTraits = .button
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func configure(count: Int) {
        let r: CGFloat = count >= 100 ? 22 : (count >= 10 ? 19 : 16)
        let size = CGSize(width: r * 2 + 6, height: r * 2 + 6)
        let renderer = UIGraphicsImageRenderer(size: size)
        image = renderer.image { ctx in
            let cg = ctx.cgContext
            let green = UIColor(red: 0.24, green: 0.56, blue: 0.37, alpha: 1)
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            green.withAlphaComponent(0.25).setFill()
            cg.fillEllipse(in: CGRect(x: center.x - r - 3, y: center.y - r - 3, width: (r + 3) * 2, height: (r + 3) * 2))
            green.setFill()
            cg.fillEllipse(in: CGRect(x: center.x - r, y: center.y - r, width: r * 2, height: r * 2))
            UIColor.white.setStroke()
            cg.setLineWidth(2.2)
            cg.strokeEllipse(in: CGRect(x: center.x - r, y: center.y - r, width: r * 2, height: r * 2).insetBy(dx: 1, dy: 1))
            let text = "\(count)" as NSString
            let font = UIFont.systemFont(ofSize: count >= 100 ? 11 : 12.5, weight: .heavy)
            let attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: UIColor.white]
            let ts = text.size(withAttributes: attrs)
            text.draw(at: CGPoint(x: center.x - ts.width / 2, y: center.y - ts.height / 2), withAttributes: attrs)
        }
        accessibilityLabel = L10n.campsMapCluster(count)
        accessibilityIdentifier = "camps.map.cluster.\(count)"
    }
}

final class UserDotAnnotationView: MKAnnotationView {
    static let reuseId = "camp.user"

    override init(annotation: MKAnnotation?, reuseIdentifier: String?) {
        super.init(annotation: annotation, reuseIdentifier: reuseIdentifier)
        clusteringIdentifier = nil
        displayPriority = .required
        canShowCallout = false
        centerOffset = .zero
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func configure() {
        clusteringIdentifier = nil
        displayPriority = .required
        let size = CGSize(width: 36, height: 36)
        let renderer = UIGraphicsImageRenderer(size: size)
        image = renderer.image { ctx in
            let cg = ctx.cgContext
            let blue = UIColor(red: 0.23, green: 0.51, blue: 0.96, alpha: 1)
            blue.withAlphaComponent(0.18).setFill()
            cg.fillEllipse(in: CGRect(x: 0, y: 0, width: 36, height: 36))
            UIColor.white.setFill()
            cg.fillEllipse(in: CGRect(x: 9, y: 9, width: 18, height: 18))
            blue.setFill()
            cg.fillEllipse(in: CGRect(x: 12, y: 12, width: 12, height: 12))
        }
        accessibilityLabel = L10n.campsMapYouAreHere
        accessibilityIdentifier = "camps.map.userLocation"
    }
}

// MARK: - SwiftUI shell (same API as before)

struct CampsiteMapView: View {
    @EnvironmentObject private var theme: ThemeManager
    @EnvironmentObject private var language: AppLanguage
    var userLocation: CLLocation?
    var locationState: CampsiteLocator.State = .located
    var onLocate: () -> Void = {}
    var onOpen: (Campsite) -> Void

    @StateObject private var controller = CampMapController()

    private var ink: Color { theme.palette.textTitle }

    private var locationMessage: String? {
        switch locationState {
        case .denied: return L10n.campsMapLocationOff
        case .failed: return L10n.campsMapLocationFailed
        case .located: return userLocation == nil ? L10n.campsMapLocationFailed : nil
        default: return L10n.campsLocating
        }
    }

    var body: some View {
        ZStack {
            CampMapKitRepresentable(
                userLocation: userLocation,
                controller: controller,
                onOpen: onOpen
            )
            .accessibilityIdentifier("camps.map")

            VStack {
                Text(L10n.campsMapHint)
                    .font(.system(size: 11.5, weight: .bold, design: .rounded))
                    .foregroundStyle(ink.opacity(0.85))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Capsule().fill(theme.palette.cardBg.opacity(0.9)))
                    .padding(.top, 8)
                    .allowsHitTesting(false)
                Spacer()
            }

            VStack {
                Spacer()
                HStack(alignment: .bottom) {
                    Spacer()
                    VStack(spacing: 8) {
                        zoomButton("plus", id: "camps.map.zoomIn") { controller.zoom(factor: 1.7) }
                        zoomButton("minus", id: "camps.map.zoomOut") { controller.zoom(factor: 1 / 1.7) }
                        zoomButton("location.fill", id: "camps.map.myLocation") {
                            if let userLocation {
                                controller.centerOn(userLocation.coordinate)
                            } else {
                                onLocate()
                            }
                        }
                    }
                    .padding(12)
                }
            }

            if userLocation == nil, let message = locationMessage {
                VStack {
                    Spacer()
                    HStack(spacing: 8) {
                        Image(systemName: "location.slash.fill")
                            .font(.system(size: 12, weight: .bold))
                        Text(message)
                            .font(.system(size: 11.5, weight: .bold, design: .rounded))
                            .multilineTextAlignment(.leading)
                        if locationState == .denied, let url = URL(string: UIApplication.openSettingsURLString) {
                            Link(L10n.campsOpenSettings, destination: url)
                                .font(.system(size: 11.5, weight: .heavy, design: .rounded))
                        } else if locationState == .failed {
                            Button(L10n.campsRetry) { onLocate() }
                                .font(.system(size: 11.5, weight: .heavy, design: .rounded))
                        }
                    }
                    .foregroundStyle(ink)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(theme.palette.cardBg.opacity(0.95)))
                    .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(theme.palette.cardBorder, lineWidth: 1.1))
                    .padding(.horizontal, 56)
                    .padding(.bottom, 12)
                    .accessibilityIdentifier("camps.map.locationStatus")
                }
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(theme.palette.cardBorder, lineWidth: 1.2))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("camps.map")
        // language changes refresh annotation titles
        .id(language.effective)
    }

    private func zoomButton(_ symbol: String, id: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 16, weight: .heavy))
                .foregroundStyle(ink)
                .frame(width: 38, height: 38)
                .background(Circle().fill(theme.palette.cardBg.opacity(0.95)))
                .overlay(Circle().stroke(theme.palette.cardBorder, lineWidth: 1.1))
                .shadow(color: .black.opacity(0.08), radius: 3, y: 1)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(id)
    }
}
