import Foundation

/// Client-side VIN validation (ISO 3779) before calling NHTSA vPIC.
enum VINValidator {
    private static let transliteration: [Character: Int] = [
        "A": 1, "B": 2, "C": 3, "D": 4, "E": 5, "F": 6, "G": 7, "H": 8,
        "J": 1, "K": 2, "L": 3, "M": 4, "N": 5, "P": 7, "R": 9,
        "S": 2, "T": 3, "U": 4, "V": 5, "W": 6, "X": 7, "Y": 8, "Z": 9,
        "0": 0, "1": 1, "2": 2, "3": 3, "4": 4, "5": 5, "6": 6, "7": 7, "8": 8, "9": 9
    ]

    private static let weights = [8, 7, 6, 5, 4, 3, 2, 10, 0, 9, 8, 7, 6, 5, 4, 3, 2]

    enum ValidationError: LocalizedError, Equatable {
        case wrongLength
        case invalidCharacters
        case badCheckDigit

        var errorDescription: String? {
            switch self {
            case .wrongLength:
                return "VIN must be exactly 17 characters."
            case .invalidCharacters:
                return "VIN can only use letters and digits (no I, O, or Q)."
            case .badCheckDigit:
                return "VIN check digit is invalid."
            }
        }
    }

    static func normalize(_ vin: String) -> String {
        vin.uppercased().filter { !$0.isWhitespace && $0 != "-" }
    }

    static func validate(_ vin: String) -> Result<String, ValidationError> {
        let normalized = normalize(vin)
        guard normalized.count == 17 else { return .failure(.wrongLength) }

        let invalid: Set<Character> = ["I", "O", "Q"]
        for ch in normalized {
            if invalid.contains(ch) || transliteration[ch] == nil {
                return .failure(.invalidCharacters)
            }
        }

        guard checkDigitIsValid(normalized) else {
            return .failure(.badCheckDigit)
        }
        return .success(normalized)
    }

    static func checkDigitIsValid(_ vin: String) -> Bool {
        guard vin.count == 17 else { return false }
        var sum = 0
        for (index, ch) in vin.enumerated() {
            guard let value = transliteration[ch] else { return false }
            sum += value * weights[index]
        }
        let remainder = sum % 11
        let expected: Character = remainder == 10 ? "X" : Character(String(remainder))
        return vin[vin.index(vin.startIndex, offsetBy: 8)] == expected
    }
}
