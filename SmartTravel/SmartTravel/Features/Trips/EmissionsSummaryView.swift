import Charts
import SwiftData
import SwiftUI

enum SummaryRange: String, CaseIterable, Identifiable {
    case week
    case month
    case year
    case all

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .week: return "Week"
        case .month: return "Month"
        case .year: return "Year"
        case .all: return "All"
        }
    }

    var startDate: Date? {
        let cal = Calendar.current
        let now = Date()
        switch self {
        case .week: return cal.date(byAdding: .day, value: -7, to: now)
        case .month: return cal.date(byAdding: .month, value: -1, to: now)
        case .year: return cal.date(byAdding: .year, value: -1, to: now)
        case .all: return nil
        }
    }
}

struct EmissionsSummaryView: View {
    @Query(sort: \Trip.date, order: .forward) private var trips: [Trip]
    @State private var range: SummaryRange = .month

    private var filtered: [Trip] {
        guard let start = range.startDate else { return trips }
        return trips.filter { $0.date >= start }
    }

    private var totalGrams: Double {
        filtered.reduce(0) { $0 + $1.co2Grams }
    }

    private var byMode: [(TransportMode, Double)] {
        TransportMode.allCases.compactMap { mode in
            let sum = filtered.filter { $0.mode == mode }.reduce(0) { $0 + $1.co2Grams }
            return sum > 0 ? (mode, sum) : nil
        }
    }

    private var byVehicle: [(String, Double)] {
        var map: [String: Double] = [:]
        for trip in filtered {
            let key = trip.vehicle?.displayName ?? "No vehicle / non-driving"
            map[key, default: 0] += trip.co2Grams
        }
        return map.sorted { $0.value > $1.value }
    }

    private var dailyPoints: [(Date, Double)] {
        let cal = Calendar.current
        var map: [Date: Double] = [:]
        for trip in filtered {
            let day = cal.startOfDay(for: trip.date)
            map[day, default: 0] += trip.co2Grams
        }
        return map.keys.sorted().map { ($0, map[$0]!) }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    Picker("Range", selection: $range) {
                        ForEach(SummaryRange.allCases) { item in
                            Text(item.displayName).tag(item)
                        }
                    }
                    .pickerStyle(.segmented)

                    VStack(alignment: .leading, spacing: 4) {
                        Text("Total CO₂")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text("\(Int(totalGrams.rounded())) g")
                            .font(.largeTitle.weight(.bold))
                        Text("\(filtered.count) trips · local only (not synced)")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }

                    if !dailyPoints.isEmpty {
                        Text("Trend")
                            .font(.headline)
                        Chart(dailyPoints, id: \.0) { point in
                            BarMark(
                                x: .value("Day", point.0, unit: .day),
                                y: .value("CO₂ g", point.1)
                            )
                            .foregroundStyle(Color(red: 0.12, green: 0.45, blue: 0.55))
                        }
                        .frame(height: 180)
                    }

                    if !byMode.isEmpty {
                        Text("By mode")
                            .font(.headline)
                        Chart(byMode, id: \.0) { item in
                            SectorMark(
                                angle: .value("g", item.1),
                                innerRadius: .ratio(0.5)
                            )
                            .foregroundStyle(by: .value("Mode", item.0.displayName))
                        }
                        .frame(height: 200)

                        ForEach(byMode, id: \.0) { item in
                            HStack {
                                Text(item.0.displayName)
                                Spacer()
                                Text("\(Int(item.1.rounded())) g")
                                    .foregroundStyle(.secondary)
                            }
                            .font(.subheadline)
                        }
                    }

                    if !byVehicle.isEmpty {
                        Text("By vehicle")
                            .font(.headline)
                        ForEach(byVehicle, id: \.0) { item in
                            HStack {
                                Text(item.0)
                                Spacer()
                                Text("\(Int(item.1.rounded())) g")
                                    .foregroundStyle(.secondary)
                            }
                            .font(.subheadline)
                        }
                    }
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
        }
    }
}
