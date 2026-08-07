import Foundation

struct MilestoneDefinition: Identifiable, Sendable {
    let id: String
    let title: String
    let subtitle: String
    let symbolName: String
}

/// The 9 achievements from the redesign spec, plus a pure evaluator that decides which are earned
/// from all-time trip data. `EmissionsView` persists newly-earned ids as `Milestone` rows the first
/// time they're crossed; earning is permanent even if the underlying stat later regresses.
enum MilestoneDefinitions {
    static let all: [MilestoneDefinition] = [
        MilestoneDefinition(id: "saved10kg", title: "First 10 kg saved", subtitle: "vs. driving everywhere", symbolName: "leaf.fill"),
        MilestoneDefinition(id: "transit20", title: "20 transit trips", subtitle: "Rode transit 20 times", symbolName: "bus.fill"),
        MilestoneDefinition(id: "streak10", title: "10-day streak", subtitle: "10 days under target in a row", symbolName: "flame.fill"),
        MilestoneDefinition(id: "saved100kg", title: "100 kg saved", subtitle: "vs. driving everywhere", symbolName: "leaf.fill"),
        MilestoneDefinition(id: "walked50", title: "50 walked trips", subtitle: "Walked 50 trips", symbolName: "figure.walk"),
        MilestoneDefinition(id: "firstEV", title: "First EV trip", subtitle: "Logged a trip in an EV", symbolName: "bolt.car.fill"),
        MilestoneDefinition(id: "streak30", title: "30-day streak", subtitle: "30 days under target in a row", symbolName: "flame.fill"),
        MilestoneDefinition(id: "carFreeWeek", title: "Car-free week", subtitle: "7 days without driving", symbolName: "figure.walk.motion"),
        MilestoneDefinition(id: "saved500kg", title: "500 kg saved", subtitle: "vs. driving everywhere", symbolName: "leaf.fill")
    ]

    struct Stats {
        let allTimeSavedKg: Double
        let transitTripCount: Int
        let walkedTripCount: Int
        let hasEVTrip: Bool
        let bestStreakEver: Int
        let hasCarFreeWeek: Bool
    }

    static func earnedIDs(for stats: Stats) -> Set<String> {
        var earned: Set<String> = []
        if stats.allTimeSavedKg >= 10 { earned.insert("saved10kg") }
        if stats.allTimeSavedKg >= 100 { earned.insert("saved100kg") }
        if stats.allTimeSavedKg >= 500 { earned.insert("saved500kg") }
        if stats.transitTripCount >= 20 { earned.insert("transit20") }
        if stats.walkedTripCount >= 50 { earned.insert("walked50") }
        if stats.hasEVTrip { earned.insert("firstEV") }
        if stats.bestStreakEver >= 10 { earned.insert("streak10") }
        if stats.bestStreakEver >= 30 { earned.insert("streak30") }
        if stats.hasCarFreeWeek { earned.insert("carFreeWeek") }
        return earned
    }
}
