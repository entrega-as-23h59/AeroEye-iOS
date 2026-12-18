//
//  APIClient.swift
//  AeroEye
//
//  Async client for the AeroEye API (Laravel Sanctum, bearer tokens).
//

import Foundation
import UIKit

enum APIError: Error {
    /// 401 on /login — wrong email or password.
    case invalidCredentials
    /// Any other 401 — missing or expired bearer token.
    case unauthorized
    /// 422 with a server validation message.
    case validation(String)
    /// Any other non-2xx response.
    case server(status: Int, message: String?)
    /// Response body did not match the expected shape.
    case decoding
    /// No response or a malformed one.
    case transport(String)

    var userMessage: String {
        switch self {
        case .invalidCredentials:
            return "Invalid email or password."
        case .unauthorized:
            return "Your session has expired. Please sign in again."
        case .validation(let message):
            return message
        case .server(let status, let message):
            if let message = message, !message.isEmpty { return message }
            return "The server responded with an error (\(status))."
        case .decoding:
            return "The server response could not be read."
        case .transport:
            return "Could not reach the server. Check your connection and try again."
        }
    }
}

final class APIClient {
    static let shared = APIClient()

    let baseURL: URL
    private let urlSession: URLSession

    init(baseURL: URL = URL(string: "https://api.redylab.dpdns.org/api")!,
         urlSession: URLSession = .shared) {
        self.baseURL = baseURL
        self.urlSession = urlSession
    }

    // MARK: - Endpoints

    /// POST /login
    func login(email: String, password: String) async throws -> AuthSession {
        let body: [String: Any] = [
            "email": email,
            "password": password,
            "device_name": Self.deviceName
        ]

        do {
            let data = try await request("login", method: "POST", body: body)
            let payload = try decode(LoginResponse.self, from: data)
            guard let session = payload.session else { throw APIError.decoding }
            return session
        } catch APIError.unauthorized {
            throw APIError.invalidCredentials
        }
    }

    /// GET /factories
    func factories(token: String) async throws -> [Factory] {
        let data = try await request("factories", token: token)
        return try decode(PaginatedResponse<Factory>.self, from: data).data
    }

    /// GET /machines?factory=<id>
    func machines(token: String, factoryId: Int) async throws -> [APIMachine] {
        let data = try await request(
            "machines",
            query: [URLQueryItem(name: "factory", value: String(factoryId))],
            token: token
        )
        return try decode(PaginatedResponse<APIMachine>.self, from: data).data
    }

    // MARK: - Request plumbing

    private func request(_ path: String,
                         method: String = "GET",
                         query: [URLQueryItem] = [],
                         body: [String: Any]? = nil,
                         token: String? = nil) async throws -> Data {
        guard var components = URLComponents(url: baseURL.appendingPathComponent(path),
                                             resolvingAgainstBaseURL: false) else {
            throw APIError.transport("Invalid URL")
        }
        if !query.isEmpty { components.queryItems = query }
        guard let url = components.url else { throw APIError.transport("Invalid URL") }

        var request = URLRequest(url: url)
        request.httpMethod = method
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.timeoutInterval = 30

        if let body = body {
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = try JSONSerialization.data(withJSONObject: body)
        }

        if let token = token, !token.isEmpty {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }

        let result: (data: Data, response: URLResponse)
        do {
            result = try await urlSession.data(for: request)
        } catch {
            throw APIError.transport(error.localizedDescription)
        }

        let data = result.data
        guard let http = result.response as? HTTPURLResponse else {
            throw APIError.transport("Invalid response")
        }

        guard (200..<300).contains(http.statusCode) else {
            throw Self.error(from: data, status: http.statusCode)
        }

        return data
    }

    private func decode<T: Decodable>(_ type: T.Type, from data: Data) throws -> T {
        do {
            return try JSONDecoder().decode(type, from: data)
        } catch {
            throw APIError.decoding
        }
    }

    // MARK: - Errors

    private struct ErrorEnvelope: Decodable {
        let message: String?
        let errors: [String: [String]]?
    }

    private static func error(from data: Data, status: Int) -> APIError {
        let envelope = try? JSONDecoder().decode(ErrorEnvelope.self, from: data)
        let detail: String? = envelope?.errors?.values.flatMap { $0 }.first ?? envelope?.message

        if status == 401 { return .unauthorized }
        if status == 422, let detail = detail { return .validation(detail) }
        return .server(status: status, message: detail)
    }

    private static var deviceName: String {
        let name = UIDevice.current.name.trimmingCharacters(in: .whitespacesAndNewlines)
        return name.isEmpty ? "iOS device" : name
    }
}

// MARK: - Response envelopes

private struct NestedList<T: Decodable>: Decodable {
    let data: [T]
}

/// Accepts both `{"data": [...]}` and a nested `{"data": {"data": [...]}}` shape.
private struct PaginatedResponse<T: Decodable>: Decodable {
    let data: [T]

    private enum CodingKeys: String, CodingKey {
        case data
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        if let list = try? container.decode([T].self, forKey: .data) {
            data = list
            return
        }
        if let nested = try? container.decode(NestedList<T>.self, forKey: .data) {
            data = nested.data
            return
        }
        data = []
    }
}

private struct NestedLogin: Decodable {
    let user: AuthUser
    let token: String
}

/// Accepts both `{"user": ..., "token": ...}` and `{"data": {"user": ..., "token": ...}}`.
private struct LoginResponse: Decodable {
    let user: AuthUser?
    let token: String?
    let data: NestedLogin?

    private enum CodingKeys: String, CodingKey {
        case user, token, data
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        user = try? container.decode(AuthUser.self, forKey: .user)
        token = try? container.decode(String.self, forKey: .token)
        data = try? container.decode(NestedLogin.self, forKey: .data)
    }

    var session: AuthSession? {
        if let data = data { return AuthSession(user: data.user, token: data.token) }
        if let user = user, let token = token { return AuthSession(user: user, token: token) }
        return nil
    }
}
