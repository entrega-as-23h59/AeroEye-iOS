//
//  SampleData.swift
//  AeroEye
//
//  Offline fixtures used by SwiftUI previews. They mirror the API payloads.
//

import Foundation

enum SampleData {
    static let factories: [Factory] = [
        Factory(id: 1, enterpriseId: 1, name: "Unidade São Paulo", code: "SP-01", location: "São Paulo, SP"),
        Factory(id: 2, enterpriseId: 1, name: "Unidade Recife", code: "PE-01", location: "Recife, PE")
    ]

    static let machines: [Machine] = [
        Machine(api: APIMachine(id: 1, factoryId: 1, name: "Máquina 1", code: "PRS-01", location: "Piso 1",
                                maxTemperature: 75, maxNoise: 90,
                                currentTemperature: 62, currentNoise: 78)),
        Machine(api: APIMachine(id: 2, factoryId: 1, name: "Máquina 2", code: "PRS-02", location: "Piso 1",
                                maxTemperature: 75, maxNoise: 90,
                                currentTemperature: 84, currentNoise: 71)),
        Machine(api: APIMachine(id: 3, factoryId: 1, name: "Compressor 3", code: "CMP-03", location: "Piso 2",
                                maxTemperature: 80, maxNoise: 85,
                                currentTemperature: 55, currentNoise: 96)),
        Machine(api: APIMachine(id: 4, factoryId: 1, name: "Torno 4", code: "TRN-04", location: "Piso 2",
                                maxTemperature: 70, maxNoise: 90,
                                currentTemperature: 91, currentNoise: 98))
    ]
}
