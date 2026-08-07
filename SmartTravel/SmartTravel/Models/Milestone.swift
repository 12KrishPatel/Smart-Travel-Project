import Foundation
import SwiftData

/// Persists which achievements have been earned. `id` matches a `MilestoneDefinitions` key.
/// Once earned, a milestone is never revoked even if the underlying stat later regresses.
@Model
final class Milestone {
    @Attribute(.unique) var id: String
    var earnedAt: Date

    init(id: String, earnedAt: Date = .now) {
        self.id = id
        self.earnedAt = earnedAt
    }
}
