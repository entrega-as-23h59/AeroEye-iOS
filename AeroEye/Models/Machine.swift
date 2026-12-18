//
//  Machine.swift
//  AeroEye
//
//  Presentation model for a machine. Machines are built from the API payload
//  in APIModels.swift; status is derived from the live readings.
//

import SwiftUI
import Foundation

struct MachineMetric: Identifiable {
    let id = UUID()
    let label: String
    let value: String
}

enum MachineStatus {
    case normal
    case anomaly(String)
    case warning(String)

    var label: String {
        switch self {
        case .normal:
            return "Normal"
        case .anomaly(let detail):
            return "Anomaly: \(detail)"
        case .warning(let detail):
            return "Warning: \(detail)"
        }
    }

    var isNormal: Bool {
        if case .normal = self {
            return true
        }
        return false
    }

    var tint: Color {
        switch self {
        case .normal:
            return AeroTheme.success
        case .anomaly:
            return AeroTheme.danger
        case .warning:
            return AeroTheme.warning
        }
    }
}

struct Machine: Identifiable {
    let id: String
    let code: String
    let name: String
    let symbol: String
    let status: MachineStatus
    /// Utilisation against the machine limits (0–100). Nil when unknown.
    let operational: Double?
    let lastEvent: String?
    let trend: [Double]
    let metrics: [MachineMetric]
    let recommendation: String
    let location: String?
    let currentTemperature: Double
    let currentNoise: Double
    let maxTemperature: Double
    let maxNoise: Double

    var isTemperatureExceeded: Bool { currentTemperature > maxTemperature }
    var isNoiseExceeded: Bool { currentNoise > maxNoise }
}

// MARK: - API mapping

extension Machine {
    init(api: APIMachine) {
        let temperatureExceeded = api.currentTemperature > api.maxTemperature
        let noiseExceeded = api.currentNoise > api.maxNoise

        let status: MachineStatus
        switch (temperatureExceeded, noiseExceeded) {
        case (true, true):
            status = .anomaly("High temp & noise")
        case (true, false):
            status = .anomaly("High temperature")
        case (false, true):
            status = .anomaly("High noise")
        case (false, false):
            status = .normal
        }

        let temperatureLoad = api.maxTemperature > 0 ? api.currentTemperature / api.maxTemperature : 0
        let noiseLoad = api.maxNoise > 0 ? api.currentNoise / api.maxNoise : 0
        let load = min(100, max(0, max(temperatureLoad, noiseLoad) * 100))

        var metrics: [MachineMetric] = []
        if let location = api.location, !location.isEmpty {
            metrics.append(MachineMetric(label: "Location", value: location))
        }
        metrics.append(MachineMetric(label: "Temperature", value: "\(Self.reading(api.currentTemperature))°C"))
        metrics.append(MachineMetric(label: "Max temperature", value: "\(Self.reading(api.maxTemperature))°C"))
        metrics.append(MachineMetric(label: "Noise", value: "\(Self.reading(api.currentNoise)) dB"))
        metrics.append(MachineMetric(label: "Max noise", value: "\(Self.reading(api.maxNoise)) dB"))

        let displayCode: String
        if let code = api.code, !code.isEmpty {
            displayCode = code
        } else {
            displayCode = "#\(api.id)"
        }

        self.init(
            id: "machine-\(api.id)",
            code: displayCode,
            name: api.name,
            symbol: "gearshape",
            status: status,
            operational: load,
            lastEvent: nil,
            trend: [],
            metrics: metrics,
            recommendation: Self.recommendation(for: api,
                                                temperatureExceeded: temperatureExceeded,
                                                noiseExceeded: noiseExceeded),
            location: api.location,
            currentTemperature: api.currentTemperature,
            currentNoise: api.currentNoise,
            maxTemperature: api.maxTemperature,
            maxNoise: api.maxNoise
        )
    }

    /// Formats a reading without trailing zeros: 75 → "75", 72.5 → "72.5".
    static func reading(_ value: Double) -> String {
        if value == value.rounded() {
            return String(format: "%.0f", value)
        }
        return String(format: "%.1f", value)
    }

    private static func recommendation(for api: APIMachine,
                                       temperatureExceeded: Bool,
                                       noiseExceeded: Bool) -> String {
        switch (temperatureExceeded, noiseExceeded) {
        case (true, true):
            return "Temperature is \(reading(api.currentTemperature - api.maxTemperature))°C and noise is \(reading(api.currentNoise - api.maxNoise)) dB above their limits. Reduce load and inspect the machine within 24 hours."
        case (true, false):
            return "Temperature is \(reading(api.currentTemperature - api.maxTemperature))°C above the \(reading(api.maxTemperature))°C limit. Reduce load and check the cooling circuit."
        case (false, true):
            return "Noise is \(reading(api.currentNoise - api.maxNoise)) dB above the \(reading(api.maxNoise)) dB limit. Inspect bearings, mounts and moving parts."
        case (false, false):
            return "No action required. All readings are within range."
        }
    }
}
