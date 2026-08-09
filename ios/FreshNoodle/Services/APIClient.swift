import Foundation

enum APIError: Error, LocalizedError {
    case invalidURL
    case invalidResponse
    case server(status: Int, message: String)
    case decoding(Error)
    case network(Error)

    var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "Invalid request URL."
        case .invalidResponse:
            return "The server returned an unexpected response."
        case .server(let status, let message):
            return "Server error (\(status)): \(message)"
        case .decoding:
            return "Couldn't understand the server's response."
        case .network(let error):
            return error.localizedDescription
        }
    }
}

private struct ServerErrorBody: Decodable {
    let error: String?
}

/// Thin async/await REST client for the Fresh Noodle backend. Holds the
/// bearer token in memory (persisted separately via `KeychainStore` /
/// `SessionStore`) and centralizes JSON date coding to match the backend's
/// `JSON.stringify`-produced ISO 8601 timestamps.
actor APIClient {
    static let shared = APIClient()

    private let session = URLSession(configuration: .default)
    private var token: String?

    private let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        let withFractional = ISO8601DateFormatter()
        withFractional.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let plain = ISO8601DateFormatter()
        plain.formatOptions = [.withInternetDateTime]

        decoder.dateDecodingStrategy = .custom { decoder in
            let container = try decoder.singleValueContainer()
            let raw = try container.decode(String.self)
            if let date = withFractional.date(from: raw) { return date }
            if let date = plain.date(from: raw) { return date }
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "Unrecognized date: \(raw)")
        }
        return decoder
    }()

    private let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }()

    func setToken(_ token: String?) {
        self.token = token
    }

    // MARK: - JSON requests

    func request<Response: Decodable>(
        _ path: String,
        method: String = "GET",
        query: [String: String] = [:],
        body: Encodable? = nil
    ) async throws -> Response {
        let data = try await requestData(path, method: method, query: query, body: body)
        do {
            return try decoder.decode(Response.self, from: data)
        } catch {
            throw APIError.decoding(error)
        }
    }

    /// For endpoints with no meaningful response body.
    func requestVoid(_ path: String, method: String = "POST", body: Encodable? = nil) async throws {
        _ = try await requestData(path, method: method, query: [:], body: body)
    }

    private func requestData(
        _ path: String,
        method: String,
        query: [String: String],
        body: Encodable?
    ) async throws -> Data {
        guard var components = URLComponents(url: AppConfig.baseURL.appendingPathComponent(path), resolvingAgainstBaseURL: false) else {
            throw APIError.invalidURL
        }
        if !query.isEmpty {
            components.queryItems = query.map { URLQueryItem(name: $0.key, value: $0.value) }
        }
        guard let url = components.url else { throw APIError.invalidURL }

        var request = URLRequest(url: url)
        request.httpMethod = method
        if let token {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
        if let body {
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = try encoder.encode(AnyEncodable(body))
        }

        return try await perform(request)
    }

    // MARK: - Multipart upload (delivery photo capture)

    func upload<Response: Decodable>(
        _ path: String,
        fields: [String: String],
        fileFieldName: String,
        fileName: String,
        mimeType: String,
        fileData: Data
    ) async throws -> Response {
        let boundary = "FreshNoodle-\(UUID().uuidString)"
        var request = URLRequest(url: AppConfig.baseURL.appendingPathComponent(path))
        request.httpMethod = "POST"
        if let token {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
        request.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")

        var body = Data()
        for (key, value) in fields {
            body.append("--\(boundary)\r\n".utf8Data)
            body.append("Content-Disposition: form-data; name=\"\(key)\"\r\n\r\n".utf8Data)
            body.append("\(value)\r\n".utf8Data)
        }
        body.append("--\(boundary)\r\n".utf8Data)
        body.append("Content-Disposition: form-data; name=\"\(fileFieldName)\"; filename=\"\(fileName)\"\r\n".utf8Data)
        body.append("Content-Type: \(mimeType)\r\n\r\n".utf8Data)
        body.append(fileData)
        body.append("\r\n--\(boundary)--\r\n".utf8Data)

        request.httpBody = body

        let data = try await perform(request)
        do {
            return try decoder.decode(Response.self, from: data)
        } catch {
            throw APIError.decoding(error)
        }
    }

    private func perform(_ request: URLRequest) async throws -> Data {
        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch {
            throw APIError.network(error)
        }

        guard let http = response as? HTTPURLResponse else {
            throw APIError.invalidResponse
        }

        guard (200..<300).contains(http.statusCode) else {
            let message = (try? decoder.decode(ServerErrorBody.self, from: data))?.error
            throw APIError.server(status: http.statusCode, message: message ?? "Unknown error")
        }

        return data
    }
}

private extension String {
    var utf8Data: Data { Data(utf8) }
}

/// Type-erasing wrapper so `request(_:body:)` can accept any `Encodable`.
private struct AnyEncodable: Encodable {
    private let encodeClosure: (Encoder) throws -> Void

    init(_ wrapped: Encodable) {
        self.encodeClosure = wrapped.encode
    }

    func encode(to encoder: Encoder) throws {
        try encodeClosure(encoder)
    }
}
