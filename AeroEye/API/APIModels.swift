//
//  APIModels.swift
//  AeroEye
//
//  Wire models for the AeroEye API (api.redylab.dpdns.org).
//

import Foundation

// MARK: - Auth

struct AuthUser: Decodable, Identifiable, Equatable {
    let id: Int
    let name: String
    let email: String
    let role: String?
}

struct AuthSession: Decodable {
    let user: AuthUser
    let token: String
}

// MARK: - Factory

struct Factory: Decodable, Identifiable, Equatable {
    let id: Int
    let enterpriseId: Int?
    let name: String
    let code: String?
    let location: String?

    enum CodingKeys: String, CodingKey {
        case id
        case enterpriseId = "enterprise_id"
        case name
        case code
        case location
    }

    var subtitle: String? {
        var parts: [String] = []
        if let code = code, !code.isEmpty { parts.append(code) }
        if let location = location, !location.isEmpty { parts.append(location) }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }
}

// MARK: - Machine

/// Raw machine payload. The API is expected to add live temperature / noise
/// readings in a future version, so the decoder looks for the usual key
/// spellings and falls back to 0 when the reading is not present.
struct APIMachine: Decodable, Identifiable {
    let id: Int
    let factoryId: Int?
    let name: String
    let code: String?
    let location: String?
    let maxTemperature: Double
    let maxNoise: Double
    let currentTemperature: Double
    let currentNoise: Double
    let qrCode: String?

    init(id: Int,
         factoryId: Int? = nil,
         name: String,
         code: String? = nil,
         location: String? = nil,
         maxTemperature: Double = 0,
         maxNoise: Double = 0,
         currentTemperature: Double = 0,
         currentNoise: Double = 0,
         qrCode: String? = nil) {
        self.id = id
        self.factoryId = factoryId
        self.name = name
        self.code = code
        self.location = location
        self.maxTemperature = maxTemperature
        self.maxNoise = maxNoise
        self.currentTemperature = currentTemperature
        self.currentNoise = currentNoise
        self.qrCode = qrCode
    }

    private static let temperatureKeys = [
        "current_temperature", "current_temp", "currentTemperature",
        "temperature", "temp"
    ]

    private static let noiseKeys = [
        "current_noise", "current_noise_level", "currentNoise",
        "noise", "noise_level", "decibels", "db"
    ]

    /// Candidate containers a reading may be nested under.
    private static let readingContainers = [
        "current", "latest", "latest_reading", "latest_measurement",
        "current_reading", "current_values", "telemetry", "reading", "measurement"
    ]

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: AnyCodingKey.self)

        id = container.int(forKeys: ["id"]) ?? 0
        factoryId = container.int(forKeys: ["factory_id", "factoryId"])
        name = container.string(forKeys: ["name"]) ?? "Machine"
        code = container.string(forKeys: ["code"])
        location = container.string(forKeys: ["location"])
        qrCode = container.string(forKeys: ["qr_code", "qrCode"])

        maxTemperature = container.double(forKeys: [
            "max_temperature", "max_temperature_c", "maxTemperature", "temperature_limit"
        ]) ?? 0
        maxNoise = container.double(forKeys: [
            "max_noise", "max_noise_db", "max_decibels", "maxNoise", "noise_limit"
        ]) ?? 0

        let nested = container.nestedContainer(forKeys: Self.readingContainers)
        currentTemperature = container.double(forKeys: Self.temperatureKeys)
            ?? nested?.double(forKeys: Self.temperatureKeys)
            ?? 0
        currentNoise = container.double(forKeys: Self.noiseKeys)
            ?? nested?.double(forKeys: Self.noiseKeys)
            ?? 0
    }
}

// MARK: - Decoding helpers

/// Key type that lets us probe payloads for several spellings of the same field.
struct AnyCodingKey: CodingKey {
    var stringValue: String
    var intValue: Int?

    init?(stringValue: String) {
        self.stringValue = stringValue
        self.intValue = nil
    }

    init?(intValue: Int) {
        self.stringValue = String(intValue)
        self.intValue = intValue
    }
}

private func parseNumericString(_ text: String) -> Double? {
    let normalized = text
        .replacingOccurrences(of: ",", with: ".")
        .trimmingCharacters(in: .whitespacesAndNewlines)

    if let value = Double(normalized) { return value }

    // Tolerate values such as "72.5 °C" or "88 dB".
    let filtered = String(normalized.filter { "0123456789.-".contains($0) })
    return Double(filtered)
}

extension KeyedDecodingContainer where K == AnyCodingKey {
    /// First decodable number among the candidate key spellings.
    func double(forKeys keys: [String]) -> Double? {
        for raw in keys {
            guard let key = AnyCodingKey(stringValue: raw), contains(key) else { continue }
            if let value = try? decode(Double.self, forKey: key) { return value }
            if let value = try? decode(Int.self, forKey: key) { return Double(value) }
            if let text = try? decode(String.self, forKey: key), let value = parseNumericString(text) {
                return value
            }
        }
        return nil
    }

    func int(forKeys keys: [String]) -> Int? {
        for raw in keys {
            guard let key = AnyCodingKey(stringValue: raw), contains(key) else { continue }
            if let value = try? decode(Int.self, forKey: key) { return value }
            if let text = try? decode(String.self, forKey: key), let value = Int(text) { return value }
        }
        return nil
    }

    func string(forKeys keys: [String]) -> String? {
        for raw in keys {
            guard let key = AnyCodingKey(stringValue: raw), contains(key) else { continue }
            if let value = try? decode(String.self, forKey: key) { return value }
            if let value = try? decode(Int.self, forKey: key) { return String(value) }
        }
        return nil
    }

    /// First nested object among the candidate key spellings.
    func nestedContainer(forKeys keys: [String]) -> KeyedDecodingContainer<AnyCodingKey>? {
        for raw in keys {
            guard let key = AnyCodingKey(stringValue: raw) else { continue }
            if let nested = try? nestedContainer(keyedBy: AnyCodingKey.self, forKey: key) {
                return nested
            }
        }
        return nil
    }
}
