//
//  NetworkService.swift
//  TangemSdk
//
//  Created by [REDACTED_AUTHOR]
//  Copyright © 2020 Tangem AG. All rights reserved.
//

import Foundation

public class NetworkService: NetworkServiceProtocol {
    private let session: URLSession
    private let additionalHeaders: [String: String]

    public init(session: URLSession, additionalHeaders: [String: String]) {
        self.session = session
        self.additionalHeaders = additionalHeaders
    }

    deinit {
        Log.debug("NetworkService deinit")
    }

    /// Builds the request for an endpoint: its URL with the query, method, body and headers, plus the additional headers
    /// this service was created with. Returns `nil` when the endpoint's URL is invalid.
    public func prepareRequest(from endpoint: NetworkEndpoint) -> URLRequest? {
        guard var urlComponents = URLComponents(string: endpoint.baseUrl + endpoint.path) else {
            return nil
        }

        urlComponents.queryItems = endpoint.queryItems

        guard let url = urlComponents.url else {
            return nil
        }

        var urlRequest = URLRequest(url: url)
        urlRequest.httpMethod = endpoint.method
        urlRequest.httpBody = endpoint.body

        for header in endpoint.headers {
            urlRequest.addValue(header.value, forHTTPHeaderField: header.key)
        }

        for header in additionalHeaders {
            urlRequest.addValue(header.value, forHTTPHeaderField: header.key)
        }

        return urlRequest
    }

    private func map<T: Decodable>(_ data: Data, type: T.Type) -> T? {
        try? JSONDecoder().decode(T.self, from: data)
    }
}

// MARK: - async/await

public extension NetworkService {
    func request<T: Decodable>(_ endpoint: NetworkEndpoint) async throws(NetworkServiceError) -> T {
        guard let request = prepareRequest(from: endpoint) else {
            throw NetworkServiceError.failedToMakeRequest
        }

        let responseData = try await requestData(request: request)

        do {
            return try JSONDecoder.tangemSdkDecoder.decode(T.self, from: responseData)
        } catch {
            throw NetworkServiceError.mappingError(error)
        }
    }

    func requestData(request: URLRequest) async throws(NetworkServiceError) -> Data {
        do {
            Log.network(request.requestDescription)

            let (data, response) = try await session.data(for: request)
            return try NetworkService.mapResponseData(data: data, response: response)
        } catch {
            throw NetworkService.mapError(error)
        }
    }
}

// MARK: - Helpers

public extension NetworkService {
    /// Keeps a `NetworkServiceError` as it is and wraps any other error in `NetworkServiceError.urlSessionError`.
    static func mapError(_ error: Error) -> NetworkServiceError {
        return error as? NetworkServiceError ?? NetworkServiceError.urlSessionError(error)
    }

    /// Returns the body of a 2xx response. Throws `NetworkServiceError.emptyResponse` for a response that isn't HTTP,
    /// and `NetworkServiceError.statusCode` with the status code and body for any status outside 2xx.
    static func mapResponseData(data: Data, response: URLResponse) throws -> Data {
        Log.network("response: \(response)")

        guard let response = response as? HTTPURLResponse else {
            let error = NetworkServiceError.emptyResponse
            Log.network(error.localizedDescription)
            throw error
        }

        guard (200 ..< 300) ~= response.statusCode else {
            let error = NetworkServiceError.statusCode(response.statusCode, String(data: data, encoding: .utf8))
            Log.network(error.localizedDescription)
            throw error
        }

        Log.network("status code: \(response.statusCode), response: \(String(data: data, encoding: .utf8) ?? "")")
        return data
    }
}

// MARK: - Constants

private extension URLSessionConfiguration {
    static var defaultTangemSDKConfiguration: URLSessionConfiguration {
        let configuration = URLSessionConfiguration.default
        configuration.timeoutIntervalForRequest = 10
        configuration.timeoutIntervalForResource = 30
        return configuration
    }
}

// MARK: - NetworkEndpoint

public protocol NetworkEndpoint {
    var baseUrl: String { get }
    var path: String { get }
    var queryItems: [URLQueryItem]? { get }
    var method: String { get }
    var body: Data? { get }
    var headers: [String: String] { get }
}

// MARK: - NetworkServiceError

public enum NetworkServiceError: Error, LocalizedError {
    case emptyResponse
    case statusCode(Int, String?)
    case urlSessionError(Error)
    case emptyResponseData
    case mappingError(Error)
    case failedToMakeRequest

    public var errorDescription: String? {
        switch self {
        case .urlSessionError(let error):
            return error.localizedDescription
        default:
            return "\(self)"
        }
    }
}

private extension URLRequest {
    var requestDescription: String {
        return "request: \(url?.absoluteString ?? "nil"), headers: \(allHTTPHeaderFields?.keys.description ?? "[]")"
    }
}
