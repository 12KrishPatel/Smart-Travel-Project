import Foundation

struct VPICDecodeResult: Sendable, Equatable {
    let year: String
    let make: String
    let model: String
    let errorCode: String
    let errorText: String

    var isUsable: Bool {
        !year.isEmpty && !make.isEmpty && !model.isEmpty && year != "0"
    }
}

enum VPICError: LocalizedError {
    case invalidVIN(String)
    case badResponse
    case vehicleNotFound

    var errorDescription: String? {
        switch self {
        case .invalidVIN(let message):
            return message
        case .badResponse:
            return "NHTSA VIN decode failed. Try again or enter the vehicle manually."
        case .vehicleNotFound:
            return "Vehicle not found. Enter year, make, and model manually. (US-market VINs only.)"
        }
    }
}

/// NHTSA vPIC VIN decode — identifies the vehicle; emissions still come from FuelEconomy.gov.
actor VPICClient {
    static let shared = VPICClient()

    private let session: URLSession
    private let baseURL = URL(string: "https://vpic.nhtsa.dot.gov/api/vehicles")!

    init(session: URLSession = .shared) {
        self.session = session
    }

    func decode(vin rawVIN: String) async throws -> VPICDecodeResult {
        let vin: String
        switch VINValidator.validate(rawVIN) {
        case .failure(let error):
            throw VPICError.invalidVIN(error.localizedDescription)
        case .success(let validated):
            vin = validated
        }

        var components = URLComponents(
            url: baseURL.appendingPathComponent("DecodeVinValues/\(vin)"),
            resolvingAgainstBaseURL: false
        )!
        components.queryItems = [URLQueryItem(name: "format", value: "json")]
        guard let url = components.url else { throw VPICError.badResponse }

        let (data, response) = try await session.data(from: url)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw VPICError.badResponse
        }

        let decoded: VPICResponse
        do {
            decoded = try JSONDecoder().decode(VPICResponse.self, from: data)
        } catch {
            throw VPICError.badResponse
        }

        guard let first = decoded.Results.first else {
            throw VPICError.vehicleNotFound
        }

        let result = VPICDecodeResult(
            year: first.ModelYear.trimmingCharacters(in: .whitespacesAndNewlines),
            make: first.Make.trimmingCharacters(in: .whitespacesAndNewlines),
            model: first.Model.trimmingCharacters(in: .whitespacesAndNewlines),
            errorCode: first.ErrorCode,
            errorText: first.ErrorText
        )

        // ErrorCode "0" is success; non-zero often means partial or failed decode.
        if !result.isUsable {
            throw VPICError.vehicleNotFound
        }
        return result
    }
}

private struct VPICResponse: Decodable {
    let Results: [VPICResultRow]
}

private struct VPICResultRow: Decodable {
    let Make: String
    let Model: String
    let ModelYear: String
    let ErrorCode: String
    let ErrorText: String
}
