import Charts
import SwiftData
import SwiftUI

struct EmissionsView: View {
    @Query(sort: \Trip.date, order: .forward) private var trips: [Trip]
    @Query(filter: #Predicate<Vehicle> { $0.isActive }) private var activeVehicles: [Vehicle]
    @Query private var milestones: [Milestone]
    @Environment(\.modelContext) private var modelContext
    @StateObject private var viewModel = EmissionsViewModel()
    @AppStorage("dailyTargetKg") private var dailyTargetKg: Double = 3.0

    private let heroGradient = LinearGradient(
        colors: [
            Color(red: 0.1216, green: 0.4510, blue: 0.5490), // #1F738C
            Color(red: 0.1490, green: 0.5216, blue: 0.3725)  // #26855F
        ],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    rangePicker
                    heroCard
                    relatableCards
                    milestonesSection
                    dailyFootprintChart
                    whereItComesFrom
                }
                .padding()
            }
            .navigationTitle("Emissions")
            .background(
                LinearGradient(
                    colors: [
                        Color(red: 0.94, green: 0.97, blue: 0.94),
                        Color(red: 0.90, green: 0.94, blue: 0.98)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .ignoresSafeArea()
            )
            .onAppear { recompute() }
            .onChange(of: viewModel.range) { _, _ in recompute() }
            .onChange(of: trips.count) { _, _ in recompute() }
            .onChange(of: activeVehicles.first?.persistentModelID) { _, _ in recompute() }
        }
    }

    private func recompute() {
        let existingIDs = Set(milestones.map(\.id))
        viewModel.recompute(
            allTrips: trips,
            activeVehicle: activeVehicles.first,
            dailyTargetKg: dailyTargetKg,
            existingMilestoneIDs: existingIDs
        )
        guard !viewModel.newlyEarnedMilestoneIDs.isEmpty else { return }
        for id in viewModel.newlyEarnedMilestoneIDs {
            modelContext.insert(Milestone(id: id))
        }
        try? modelContext.save()
    }

    // MARK: - Range picker

    private var rangePicker: some View {
        Picker("Range", selection: $viewModel.range) {
            ForEach(SummaryRange.allCases) { item in
                Text(item.displayName).tag(item)
            }
        }
        .pickerStyle(.segmented)
    }

    // MARK: - Hero card

    private var heroCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 18) {
                ZStack {
                    Circle()
                        .stroke(Color.white.opacity(0.25), lineWidth: 8)
                    Circle()
                        .trim(from: 0, to: viewModel.streakProgress)
                        .stroke(Color.white, style: StrokeStyle(lineWidth: 8, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                    Text("\(viewModel.currentStreak)")
                        .font(.title2.bold())
                        .foregroundStyle(.white)
                }
                .frame(width: 72, height: 72)

                VStack(alignment: .leading, spacing: 4) {
                    Text("Low-carbon streak")
                        .font(.headline)
                        .foregroundStyle(.white)
                    Text(streakContextSentence)
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.85))
                }
                Spacer(minLength: 0)
            }

            Divider().overlay(Color.white.opacity(0.3))

            HStack(alignment: .top) {
                heroStat(title: "Emitted", value: RelatableUnits.kgText(viewModel.totalKgThisPeriod))
                Spacer()
                heroStat(title: "Saved vs driving", value: RelatableUnits.kgText(viewModel.savedVsDrivingKgThisPeriod))
                Spacer()
                heroStat(title: "Zero-carbon trips", value: "\(viewModel.zeroCarbonTripCount)")
            }
        }
        .padding(20)
        .background(heroGradient)
        .clipShape(RoundedRectangle(cornerRadius: 22))
    }

    private func heroStat(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value)
                .font(.subheadline.weight(.bold))
                .foregroundStyle(.white)
            Text(title)
                .font(.caption2)
                .foregroundStyle(.white.opacity(0.8))
        }
    }

    private var streakContextSentence: String {
        let target = String(format: "%.1f", dailyTargetKg)
        if viewModel.currentStreak == 0 {
            return "Log a low-carbon trip to start a streak under your \(target) kg/day target."
        }
        let dayWord = viewModel.currentStreak == 1 ? "day" : "days"
        return "\(viewModel.currentStreak) \(dayWord) under your \(target) kg/day target."
    }

    // MARK: - That's the same as

    private var relatableCards: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("That's the same as")
                .font(.headline)
            HStack(spacing: 12) {
                relatableCard(
                    icon: "tree.fill",
                    value: String(format: "%.1f", RelatableUnits.treeMonths(kg: viewModel.savedVsDrivingKgThisPeriod)),
                    unit: "tree-months",
                    footnote: RelatableUnits.kgText(viewModel.savedVsDrivingKgThisPeriod)
                )
                relatableCard(
                    icon: "car.fill",
                    value: String(format: "%.0f", RelatableUnits.drivingMilesAvoided(
                        savedKg: viewModel.savedVsDrivingKgThisPeriod,
                        vehicle: activeVehicles.first?.emissionsProfile
                    )),
                    unit: "mi of driving avoided",
                    footnote: RelatableUnits.kgText(viewModel.savedVsDrivingKgThisPeriod)
                )
            }
        }
    }

    private func relatableCard(icon: String, value: String, unit: String, footnote: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Image(systemName: icon)
                .foregroundStyle(Color(red: 0.1490, green: 0.5216, blue: 0.3725))
            Text(value)
                .font(.title2.weight(.bold))
            Text(unit)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(footnote)
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.regularMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }

    // MARK: - Milestones

    private var earnedMilestoneIDs: Set<String> {
        Set(milestones.map(\.id))
    }

    private var milestonesSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Milestones")
                .font(.headline)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 14) {
                    ForEach(MilestoneDefinitions.all) { definition in
                        milestoneTile(definition, earned: earnedMilestoneIDs.contains(definition.id))
                    }
                }
                .padding(.vertical, 4)
            }
        }
    }

    private func milestoneTile(_ definition: MilestoneDefinition, earned: Bool) -> some View {
        VStack(spacing: 8) {
            Image(systemName: definition.symbolName)
                .font(.title2)
                .foregroundStyle(.white)
                .frame(width: 54, height: 54)
                .background(earned ? AnyShapeStyle(heroGradient) : AnyShapeStyle(Color.gray.opacity(0.5)))
                .clipShape(Circle())
                .opacity(earned ? 1.0 : 0.4)

            Text(definition.title)
                .font(.caption2.weight(.semibold))
                .multilineTextAlignment(.center)
                .foregroundStyle(earned ? .primary : .secondary)
        }
        .frame(width: 84)
    }

    // MARK: - Daily footprint

    private var dailyFootprintChart: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Daily footprint")
                .font(.headline)
            if viewModel.dailyPoints.isEmpty {
                emptyStateText
            } else {
                Chart(viewModel.dailyPoints) { point in
                    BarMark(
                        x: .value("Day", point.date, unit: .day),
                        y: .value("kg CO₂", point.kg)
                    )
                    .foregroundStyle(color(forDailyKg: point.kg))
                }
                .frame(height: 180)
                .chartScrollableAxes(.horizontal)
            }
        }
    }

    private func color(forDailyKg kg: Double) -> Color {
        if kg > dailyTargetKg * 1.1 {
            return Color(red: 0.7686, green: 0.3333, blue: 0.2275) // over, #C4553A
        } else if kg >= dailyTargetKg * 0.9 {
            return Color(red: 0.8784, green: 0.6275, blue: 0.2353) // near, #E0A03C
        } else {
            return Color(red: 0.1490, green: 0.5216, blue: 0.3725) // under, #26855F
        }
    }

    // MARK: - Where it comes from

    private var whereItComesFrom: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Where it comes from")
                .font(.headline)

            if viewModel.modeBreakdown.isEmpty {
                emptyStateText
            } else {
                GeometryReader { geo in
                    HStack(spacing: 2) {
                        ForEach(viewModel.modeBreakdown) { item in
                            Rectangle()
                                .fill(item.mode.tint)
                                .frame(width: max(4, geo.size.width * fraction(of: item.kg)))
                        }
                    }
                }
                .frame(height: 18)
                .clipShape(RoundedRectangle(cornerRadius: 6))

                VStack(spacing: 8) {
                    ForEach(viewModel.modeBreakdown) { item in
                        HStack {
                            Circle()
                                .fill(item.mode.tint)
                                .frame(width: 8, height: 8)
                            Text(item.mode.displayName)
                                .font(.subheadline)
                            Spacer()
                            Text("\(item.tripCount) trips")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            Text(RelatableUnits.kgText(item.kg))
                                .font(.caption.weight(.medium))
                                .frame(width: 90, alignment: .trailing)
                        }
                    }
                }
            }
        }
    }

    private func fraction(of kg: Double) -> Double {
        let total = viewModel.modeBreakdown.reduce(0) { $0 + $1.kg }
        guard total > 0 else { return 0 }
        return kg / total
    }

    private var emptyStateText: some View {
        Text("No trips logged in this period yet.")
            .font(.caption)
            .foregroundStyle(.secondary)
    }
}
