import Foundation

enum SummaryRange: String, CaseIterable, Identifiable {
    case month
    case year
    case all

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .month: return "Month"
        case .year: return "Year"
        case .all: return "All"
        }
    }

    var startDate: Date? {
        let cal = Calendar.current
        let now = Date()
        switch self {
        case .month: return cal.date(byAdding: .month, value: -1, to: now)
        case .year: return cal.date(byAdding: .year, value: -1, to: now)
        case .all: return nil
        }
    }
}

/// Grace-day streak model: `.success` days advance the streak, `.over` days end it immediately,
/// and up to two consecutive `.empty` days (no trips logged) are tolerated without either
/// advancing or ending it — a short gap in travel or app use doesn't cost you the streak, but
/// doing nothing also never grows the number.
enum StreakCalculator {
    static let graceDays = 2

    enum DayStatus {
        case success
        case over
        case empty
    }

    struct Result {
        let current: Int
        let best: Int
    }

    static func status(kgForDay: Double?, target: Double) -> DayStatus {
        guard let kg = kgForDay else { return .empty }
        return kg < target ? .success : .over
    }

    /// Walks every calendar day from the earliest trip through `asOf`, tracking both the streak as
    /// of `asOf` (`current`) and the longest run ever achieved (`best`, used by streak milestones).
    static func compute(
        trips: [Trip],
        dailyTargetKg: Double,
        asOf: Date = .now,
        calendar: Calendar = .current
    ) -> Result {
        guard let earliest = trips.map({ calendar.startOfDay(for: $0.date) }).min() else {
            return Result(current: 0, best: 0)
        }

        var kgByDay: [Date: Double] = [:]
        for trip in trips {
            let day = calendar.startOfDay(for: trip.date)
            kgByDay[day, default: 0] += trip.co2Kilograms
        }

        let today = calendar.startOfDay(for: asOf)
        var day = earliest
        var runningStreak = 0
        var consecutiveEmpty = 0
        var best = 0

        while day <= today {
            switch status(kgForDay: kgByDay[day], target: dailyTargetKg) {
            case .success:
                runningStreak += 1
                consecutiveEmpty = 0
                best = max(best, runningStreak)
            case .empty:
                consecutiveEmpty += 1
                if consecutiveEmpty > graceDays {
                    runningStreak = 0
                }
            case .over:
                runningStreak = 0
                consecutiveEmpty = 0
            }
            guard let next = calendar.date(byAdding: .day, value: 1, to: day) else { break }
            day = next
        }

        return Result(current: runningStreak, best: best)
    }

    /// True if there's ever been a run of 7 consecutive calendar days with zero `.driving` trips.
    static func hasCarFreeWeek(trips: [Trip], asOf: Date = .now, calendar: Calendar = .current) -> Bool {
        guard let earliest = trips.map({ calendar.startOfDay(for: $0.date) }).min() else { return false }

        var drivingDays: Set<Date> = []
        for trip in trips where trip.mode == .driving {
            drivingDays.insert(calendar.startOfDay(for: trip.date))
        }

        let today = calendar.startOfDay(for: asOf)
        var day = earliest
        var consecutiveCarFree = 0
        while day <= today {
            if drivingDays.contains(day) {
                consecutiveCarFree = 0
            } else {
                consecutiveCarFree += 1
                if consecutiveCarFree >= 7 { return true }
            }
            guard let next = calendar.date(byAdding: .day, value: 1, to: day) else { break }
            day = next
        }
        return false
    }
}

@MainActor
final class EmissionsViewModel: ObservableObject {
    struct DailyPoint: Identifiable {
        let date: Date
        let kg: Double
        var id: Date { date }
    }

    struct ModeBreakdown: Identifiable {
        let mode: TransportMode
        let kg: Double
        let tripCount: Int
        var id: String { mode.rawValue }
    }

    @Published var range: SummaryRange = .month

    @Published private(set) var currentStreak = 0
    @Published private(set) var bestStreakEver = 0
    @Published private(set) var totalKgThisPeriod: Double = 0
    @Published private(set) var savedVsDrivingKgThisPeriod: Double = 0
    @Published private(set) var savedVsDrivingKgAllTime: Double = 0
    @Published private(set) var zeroCarbonTripCount = 0
    @Published private(set) var dailyPoints: [DailyPoint] = []
    @Published private(set) var modeBreakdown: [ModeBreakdown] = []
    @Published private(set) var newlyEarnedMilestoneIDs: Set<String> = []

    private var filteredTrips: [Trip] = []

    var streakProgress: Double {
        guard bestStreakEver > 0 || currentStreak > 0 else { return 0 }
        // A gently-growing ring: fills toward 1.0 as the streak approaches a month.
        return min(Double(currentStreak) / 30.0, 1.0)
    }

    func recompute(
        allTrips: [Trip],
        activeVehicle: Vehicle?,
        dailyTargetKg: Double,
        existingMilestoneIDs: Set<String>,
        now: Date = .now,
        calendar: Calendar = .current
    ) {
        let periodTrips = filterTrips(allTrips, for: range, calendar: calendar)
        filteredTrips = periodTrips

        let drivingRate = EmissionsCalculator.drivingGramsPerKilometer(vehicle: activeVehicle?.emissionsProfile)

        let streak = StreakCalculator.compute(trips: allTrips, dailyTargetKg: dailyTargetKg, asOf: now, calendar: calendar)
        currentStreak = streak.current
        bestStreakEver = streak.best

        totalKgThisPeriod = periodTrips.reduce(0) { $0 + $1.co2Kilograms }
        savedVsDrivingKgThisPeriod = max(0, savedVsDriving(periodTrips, drivingRateGramsPerKm: drivingRate))
        savedVsDrivingKgAllTime = max(0, savedVsDriving(allTrips, drivingRateGramsPerKm: drivingRate))
        zeroCarbonTripCount = periodTrips.filter { $0.mode == .walking }.count

        dailyPoints = dailyKgPoints(periodTrips, calendar: calendar)
        modeBreakdown = TransportMode.allCases.compactMap { mode in
            let tripsForMode = periodTrips.filter { $0.mode == mode }
            guard !tripsForMode.isEmpty else { return nil }
            let kg = tripsForMode.reduce(0) { $0 + $1.co2Kilograms }
            return ModeBreakdown(mode: mode, kg: kg, tripCount: tripsForMode.count)
        }

        let stats = MilestoneDefinitions.Stats(
            allTimeSavedKg: savedVsDrivingKgAllTime,
            transitTripCount: allTrips.filter { $0.mode == .transit }.count,
            walkedTripCount: allTrips.filter { $0.mode == .walking }.count,
            hasEVTrip: allTrips.contains { $0.vehicle?.isElectric == true },
            bestStreakEver: bestStreakEver,
            hasCarFreeWeek: StreakCalculator.hasCarFreeWeek(trips: allTrips, asOf: now, calendar: calendar)
        )
        let earned = MilestoneDefinitions.earnedIDs(for: stats)
        newlyEarnedMilestoneIDs = earned.subtracting(existingMilestoneIDs)
    }

    private func filterTrips(_ trips: [Trip], for range: SummaryRange, calendar: Calendar) -> [Trip] {
        guard let start = range.startDate else { return trips }
        return trips.filter { $0.date >= start }
    }

    private func savedVsDriving(_ trips: [Trip], drivingRateGramsPerKm: Double) -> Double {
        let grams = trips.reduce(0.0) { partial, trip in
            partial + (trip.distanceKilometers * drivingRateGramsPerKm - trip.co2Grams)
        }
        return grams / 1000.0
    }

    private func dailyKgPoints(_ trips: [Trip], calendar: Calendar) -> [DailyPoint] {
        var map: [Date: Double] = [:]
        for trip in trips {
            let day = calendar.startOfDay(for: trip.date)
            map[day, default: 0] += trip.co2Kilograms
        }
        return map.keys.sorted().map { DailyPoint(date: $0, kg: map[$0] ?? 0) }
    }
}
