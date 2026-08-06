import Foundation

struct FuelEconomyMenuItem: Codable, Identifiable, Hashable, Sendable {
    let text: String
    let value: String

    var id: String { value }
}

struct FuelEconomyVehicleDetail: Decodable, Sendable {
    let id: String
    let year: String
    let make: String
    let model: String
    let co2TailpipeGpm: String?
    let city08: String?
    let highway08: String?
    let comb08: String?
    let fuelType1: String?
    let atvType: String?
    let combE: String?
    let phevBlended: String?
    let drive: String?
    let trany: String?
    let displ: String?
    let cylinders: String?

    var fuelEconomyId: Int { Int(id) ?? 0 }
    var yearInt: Int { Int(year) ?? 0 }
    var co2Gpm: Double { Double(co2TailpipeGpm ?? "0") ?? 0 }
    var mpgCityValue: Double { Double(city08 ?? "0") ?? 0 }
    var mpgHighwayValue: Double { Double(highway08 ?? "0") ?? 0 }
    var mpgCombValue: Double { Double(comb08 ?? "0") ?? 0 }
    var combEValue: Double? {
        guard let combE, let value = Double(combE), value > 0 else { return nil }
        return value
    }

    var isElectric: Bool {
        let type = (atvType ?? "").uppercased()
        let fuel = (fuelType1 ?? "").lowercased()
        return type == "EV" || fuel == "electricity"
    }

    var isPHEV: Bool {
        let type = (atvType ?? "").uppercased()
        return type.contains("PLUG") || type == "PH" || (phevBlended?.lowercased() == "true")
    }

    var trimLabel: String {
        var parts: [String] = []
        if let displ, !displ.isEmpty, displ != "0", displ != "-1" {
            parts.append("\(displ)L")
        }
        if let cylinders, !cylinders.isEmpty, cylinders != "-1" {
            parts.append("\(cylinders) cyl")
        }
        if let drive, !drive.isEmpty { parts.append(drive) }
        if let trany, !trany.isEmpty { parts.append(trany) }
        return parts.isEmpty ? model : parts.joined(separator: " · ")
    }
}

enum FuelEconomyError: LocalizedError {
    case invalidURL
    case badResponse
    case decodingFailed

    var errorDescription: String? {
        switch self {
        case .invalidURL: return "Invalid FuelEconomy.gov URL."
        case .badResponse: return "FuelEconomy.gov returned an error."
        case .decodingFailed: return "Could not parse FuelEconomy.gov data."
        }
    }
}

/// US DOE/EPA FuelEconomy.gov Web Services (no API key). US-market vehicles only.
actor FuelEconomyClient {
    static let shared = FuelEconomyClient()

    private let session: URLSession
    private let baseURL = URL(string: "https://www.fueleconomy.gov/ws/rest")!
    private let cache = FuelEconomyMenuCache()

    init(session: URLSession = .shared) {
        self.session = session
    }

    func years() async throws -> [FuelEconomyMenuItem] {
        try await menu(path: "vehicle/menu/year", cacheKey: "years")
    }

    func makes(year: String) async throws -> [FuelEconomyMenuItem] {
        try await menu(path: "vehicle/menu/make", query: ["year": year], cacheKey: "makes-\(year)")
    }

    func models(year: String, make: String) async throws -> [FuelEconomyMenuItem] {
        try await menu(
            path: "vehicle/menu/model",
            query: ["year": year, "make": make],
            cacheKey: "models-\(year)-\(make)"
        )
    }

    func options(year: String, make: String, model: String) async throws -> [FuelEconomyMenuItem] {
        try await menu(
            path: "vehicle/menu/options",
            query: ["year": year, "make": make, "model": model],
            cacheKey: "options-\(year)-\(make)-\(model)"
        )
    }

    func vehicle(id: String) async throws -> FuelEconomyVehicleDetail {
        let url = baseURL.appendingPathComponent("vehicle/\(id)")
        var request = URLRequest(url: url)
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw FuelEconomyError.badResponse
        }
        do {
            return try JSONDecoder().decode(FuelEconomyVehicleDetail.self, from: data)
        } catch {
            throw FuelEconomyError.decodingFailed
        }
    }

    private func menu(
        path: String,
        query: [String: String] = [:],
        cacheKey: String
    ) async throws -> [FuelEconomyMenuItem] {
        if let cached = cache.get(cacheKey) {
            return cached
        }

        var components = URLComponents(
            url: baseURL.appendingPathComponent(path),
            resolvingAgainstBaseURL: false
        )!
        if !query.isEmpty {
            components.queryItems = query.map { URLQueryItem(name: $0.key, value: $0.value) }
        }
        guard let url = components.url else { throw FuelEconomyError.invalidURL }

        var request = URLRequest(url: url)
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw FuelEconomyError.badResponse
        }

        if data == Data("null".utf8) {
            return []
        }

        let items: [FuelEconomyMenuItem]
        do {
            let wrapper = try JSONDecoder().decode(MenuItemsWrapper.self, from: data)
            items = wrapper.items
        } catch {
            throw FuelEconomyError.decodingFailed
        }

        cache.set(cacheKey, items: items)
        return items
    }
}

private struct MenuItemsWrapper: Decodable {
    let menuItem: MenuItemFlex?

    var items: [FuelEconomyMenuItem] {
        switch menuItem {
        case .array(let list): return list
        case .single(let item): return [item]
        case .none: return []
        }
    }

    enum MenuItemFlex: Decodable {
        case array([FuelEconomyMenuItem])
        case single(FuelEconomyMenuItem)

        init(from decoder: Decoder) throws {
            let container = try decoder.singleValueContainer()
            if let list = try? container.decode([FuelEconomyMenuItem].self) {
                self = .array(list)
            } else if let item = try? container.decode(FuelEconomyMenuItem.self) {
                self = .single(item)
            } else {
                self = .array([])
            }
        }
    }
}

/// Versioned UserDefaults cache so new model years appear after re-fetch without an app update.
final class FuelEconomyMenuCache: @unchecked Sendable {
    static let schemaVersion = 1
    private let defaults: UserDefaults
    private let memory = NSCache<NSString, CacheBox>()

    private final class CacheBox: NSObject {
        let items: [FuelEconomyMenuItem]
        init(_ items: [FuelEconomyMenuItem]) { self.items = items }
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    func get(_ key: String) -> [FuelEconomyMenuItem]? {
        let fullKey = storageKey(key)
        if let mem = memory.object(forKey: fullKey as NSString) {
            return mem.items
        }
        guard let data = defaults.data(forKey: fullKey),
              let decoded = try? JSONDecoder().decode([FuelEconomyMenuItem].self, from: data) else {
            return nil
        }
        memory.setObject(CacheBox(decoded), forKey: fullKey as NSString)
        return decoded
    }

    func set(_ key: String, items: [FuelEconomyMenuItem]) {
        let fullKey = storageKey(key)
        memory.setObject(CacheBox(items), forKey: fullKey as NSString)
        if let data = try? JSONEncoder().encode(items) {
            defaults.set(data, forKey: fullKey)
        }
    }

    private func storageKey(_ key: String) -> String {
        "fe.menu.v\(Self.schemaVersion).\(key)"
    }
}
