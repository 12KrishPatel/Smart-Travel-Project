import CoreLocation
import Foundation

/// Route result shaped like the former `/api/calculate-route` contract,
/// using coordinates instead of an encoded Google polyline.
struct RouteResult: Equatable, Sendable {
    let origin: String
    let destination: String
    let mode: TransportMode
    let distanceMeters: CLLocationDistance
    let expectedTravelTime: TimeInterval
    let coordinates: [CLLocationCoordinate2D]

    var distanceText: String {
        let formatter = MeasurementFormatter()
        formatter.unitOptions = .naturalScale
        formatter.numberFormatter.maximumFractionDigits = 1
        let measurement = Measurement(value: distanceMeters, unit: UnitLength.meters)
        return formatter.string(from: measurement)
    }

    var durationText: String {
        let formatter = DateComponentsFormatter()
        formatter.allowedUnits = [.hour, .minute]
        formatter.unitsStyle = .abbreviated
        formatter.maximumUnitCount = 2
        return formatter.string(from: expectedTravelTime) ?? "—"
    }

    var distanceKilometers: Double {
        distanceMeters / 1000.0
    }
}

extension CLLocationCoordinate2D: @retroactive Equatable {
    public static func == (lhs: CLLocationCoordinate2D, rhs: CLLocationCoordinate2D) -> Bool {
        lhs.latitude == rhs.latitude && lhs.longitude == rhs.longitude
    }
}
