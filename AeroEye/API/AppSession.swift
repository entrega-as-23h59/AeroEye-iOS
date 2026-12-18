//
//  AppSession.swift
//  AeroEye
//
//  Holds the signed-in session: bearer token, factories and the machines of
//  the selected factory. All state mutations happen on the main actor.
//

import Foundation
import Combine

final class AppSession: ObservableObject {
    @Published private(set) var isAuthenticated = false
    @Published private(set) var user: AuthUser?
    @Published private(set) var token: String?

    @Published private(set) var factories: [Factory] = []
    @Published private(set) var selectedFactory: Factory?
    @Published private(set) var machines: [Machine] = []

    @Published private(set) var isSigningIn = false
    @Published private(set) var isLoadingFactories = false
    @Published private(set) var isLoadingMachines = false

    @Published private(set) var loginError: String?
    @Published private(set) var factoriesError: String?
    @Published private(set) var machinesError: String?

    private let client: APIClient

    init(client: APIClient = .shared) {
        self.client = client
    }

    // MARK: - Derived state

    var activeAlertCount: Int {
        machines.filter { !$0.status.isNormal }.count
    }

    /// Share of machines with all readings within their limits.
    var uptimeFraction: Double {
        guard !machines.isEmpty else { return 0 }
        return Double(machines.count - activeAlertCount) / Double(machines.count)
    }

    // MARK: - Auth

    func signIn(email: String, password: String) async {
        let trimmedEmail = email.trimmingCharacters(in: .whitespacesAndNewlines)

        await MainActor.run {
            self.loginError = nil
            self.isSigningIn = true
        }

        do {
            let auth = try await client.login(email: trimmedEmail, password: password)
            await MainActor.run {
                self.user = auth.user
                self.token = auth.token
                self.isAuthenticated = true
                self.isSigningIn = false
                self.machines = []
                self.machinesError = nil
            }
            await loadFactories()
        } catch {
            let message = Self.userMessage(for: error)
            await MainActor.run {
                self.isSigningIn = false
                self.loginError = message
            }
        }
    }

    func signOut() {
        isAuthenticated = false
        user = nil
        token = nil
        factories = []
        selectedFactory = nil
        machines = []
        isSigningIn = false
        isLoadingFactories = false
        isLoadingMachines = false
        loginError = nil
        factoriesError = nil
        machinesError = nil
    }

    // MARK: - Factories

    func loadFactories() async {
        guard let token = token else { return }

        await MainActor.run {
            self.isLoadingFactories = true
            self.factoriesError = nil
        }

        do {
            let list = try await client.factories(token: token)
            let previousId = await MainActor.run { self.selectedFactory?.id }

            await MainActor.run {
                self.factories = list
                self.factoriesError = nil
                self.isLoadingFactories = false
                if let previousId = previousId, let match = list.first(where: { $0.id == previousId }) {
                    self.selectedFactory = match
                } else {
                    self.selectedFactory = list.first
                }
            }
            await loadMachines()
        } catch {
            let message = Self.userMessage(for: error)
            await MainActor.run {
                self.factories = []
                self.selectedFactory = nil
                self.machines = []
                self.factoriesError = message
                self.isLoadingFactories = false
            }
        }
    }

    func selectFactory(_ factory: Factory) async {
        let unchanged = await MainActor.run {
            self.selectedFactory?.id == factory.id && self.machinesError == nil && !self.machines.isEmpty
        }
        guard !unchanged else { return }

        await MainActor.run {
            self.selectedFactory = factory
            self.machines = []
            self.machinesError = nil
        }
        await loadMachines()
    }

    // MARK: - Machines

    func loadMachines() async {
        guard let token = token else { return }
        guard let factory = await MainActor.run(body: { self.selectedFactory }) else {
            await MainActor.run { self.machines = [] }
            return
        }

        await MainActor.run {
            self.isLoadingMachines = true
            self.machinesError = nil
        }

        do {
            let list = try await client.machines(token: token, factoryId: factory.id)
            let mapped = list.map { Machine(api: $0) }

            await MainActor.run {
                // Ignore a late response if the user switched factory meanwhile.
                guard self.selectedFactory?.id == factory.id else { return }
                self.machines = mapped
                self.machinesError = nil
                self.isLoadingMachines = false
            }
        } catch {
            let message = Self.userMessage(for: error)
            await MainActor.run {
                guard self.selectedFactory?.id == factory.id else { return }
                self.machines = []
                self.machinesError = message
                self.isLoadingMachines = false
            }
        }
    }

    func refreshMachines() async {
        await loadMachines()
    }

    // MARK: - Previews

    /// Seeds the session with sample data so SwiftUI previews can render the fleet.
    func applyPreviewData(factories: [Factory] = SampleData.factories,
                          machines: [Machine] = SampleData.machines) {
        self.factories = factories
        self.selectedFactory = factories.first
        self.machines = machines
        self.isAuthenticated = true
    }

    static func preview() -> AppSession {
        let session = AppSession()
        session.applyPreviewData()
        return session
    }

    // MARK: - Helpers

    private static func userMessage(for error: Error) -> String {
        if let apiError = error as? APIError { return apiError.userMessage }
        return "Something went wrong. Please try again."
    }
}
