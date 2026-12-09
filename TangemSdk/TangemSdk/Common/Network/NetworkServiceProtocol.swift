//
//  NetworkServiceProtocol.swift
//  TangemSdk
//
//  Created by [REDACTED_AUTHOR]
//  Copyright © 2026 Tangem AG. All rights reserved.
//

import Foundation

/// The network layer the SDK sends its requests through. `NetworkService` is the default implementation; pass your own
/// to the SDK's operations to send the requests through a different network stack, for example one that adds
/// authentication headers.
public protocol NetworkServiceProtocol {
    /// Sends a request to one of the SDK's endpoints and decodes the response body with `JSONDecoder.tangemSdkDecoder`.
    /// A response outside 2xx throws `NetworkServiceError.statusCode` with the status code and body, and a body that doesn't decode
    /// throws `NetworkServiceError.mappingError`. Card attestation reads a 403 or 404 `statusCode`, `mappingError` and
    /// `failedToMakeRequest` as a rejected card, and any other error as a network failure that attests the card offline,
    /// so a transient failure must be thrown as `urlSessionError`.
    /// `NetworkService.prepareRequest(from:)`, `NetworkService.mapResponseData(data:response:)` and `NetworkService.mapError(_:)`
    /// build the request and map the response the way the default implementation does.
    func request<T: Decodable>(_ endpoint: NetworkEndpoint) async throws(NetworkServiceError) -> T

    /// Loads raw data from a ready request, such as an artwork image at a URL the backend returned.
    func requestData(request: URLRequest) async throws(NetworkServiceError) -> Data
}
