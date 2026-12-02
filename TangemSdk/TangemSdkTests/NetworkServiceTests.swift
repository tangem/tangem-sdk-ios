//
//  NetworkServiceTests.swift
//  TangemSdk
//
//  Created by [REDACTED_AUTHOR]
//  Copyright © 2026 Tangem AG. All rights reserved.
//

import XCTest
import os
@testable import TangemSdk

class NetworkServiceTests: XCTestCase {
    func testArtworksRequestsGoThroughInjectedNetworkService() async throws {
        let largeImageURL = try XCTUnwrap(URL(string: "https://example.com/large.png"))
        let networkService = NetworkServiceSpy(
            responseJSON: #"{"image_large_url":"\#(largeImageURL.absoluteString)","image_large_signature":"00"}"#
        )
        let provider = CardArtworksProviderFactory(networkService: networkService).makeArtworksProvider(
            cardId: "AB01000000000001",
            cardPublicKey: Data([0x01, 0x02]),
            issuerPublicKey: Data([0x03, 0x04]),
            firmwareVersionType: .release
        )

        _ = try? await provider.loadArtworks()

        XCTAssertEqual(networkService.requestedPaths, ["card/artworks"])
        XCTAssertEqual(networkService.requestedDataURLs, [largeImageURL])
    }

    func testPrepareRequestBuildsEndpointRequestWithAdditionalHeaders() throws {
        let cardPublicKey = Data([0x01, 0x02])
        let endpoint = TangemEndpoint.cardData(cardId: "AB01000000000001", cardPublicKey: cardPublicKey)
        let networkService = NetworkService(session: .shared, additionalHeaders: ["api-key": "key"])

        let request = try XCTUnwrap(networkService.prepareRequest(from: endpoint))

        XCTAssertEqual(request.url?.absoluteString, endpoint.baseUrl + "card")
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.value(forHTTPHeaderField: "card_id"), "AB01000000000001")
        XCTAssertEqual(request.value(forHTTPHeaderField: "card_public_key"), cardPublicKey.hexString)
        XCTAssertEqual(request.value(forHTTPHeaderField: "api-key"), "key")
    }

    func testMapResponseDataReturnsBodyOfSuccessfulResponse() throws {
        let body = Data("{}".utf8)
        let response = try makeResponse(statusCode: 200)

        XCTAssertEqual(try NetworkService.mapResponseData(data: body, response: response), body)
    }

    func testMapResponseDataThrowsStatusCodeWithBodyOfFailedResponse() throws {
        let response = try makeResponse(statusCode: 403)

        XCTAssertThrowsError(try NetworkService.mapResponseData(data: Data("denied".utf8), response: response)) { error in
            switch error as? NetworkServiceError {
            case .statusCode(let statusCode, let body):
                XCTAssertEqual(statusCode, 403)
                XCTAssertEqual(body, "denied")
            default:
                XCTFail("Unexpected error \(error)")
            }
        }
    }

    func testMapResponseDataThrowsEmptyResponseForNonHTTPResponse() throws {
        let url = try XCTUnwrap(URL(string: "https://api.tangem.org/card"))
        let response = URLResponse(url: url, mimeType: nil, expectedContentLength: 0, textEncodingName: nil)

        XCTAssertThrowsError(try NetworkService.mapResponseData(data: Data(), response: response)) { error in
            switch error as? NetworkServiceError {
            case .emptyResponse:
                break
            default:
                XCTFail("Unexpected error \(error)")
            }
        }
    }

    func testMapErrorWrapsForeignErrorsAndKeepsNetworkServiceErrors() {
        switch NetworkService.mapError(URLError(.timedOut)) {
        case .urlSessionError(let error):
            XCTAssertEqual((error as? URLError)?.code, .timedOut)
        default:
            XCTFail("A foreign error should be wrapped in urlSessionError")
        }

        switch NetworkService.mapError(NetworkServiceError.failedToMakeRequest) {
        case .failedToMakeRequest:
            break
        default:
            XCTFail("A NetworkServiceError should be kept as is")
        }
    }
}

// MARK: - Helpers

private extension NetworkServiceTests {
    func makeResponse(statusCode: Int) throws -> HTTPURLResponse {
        let url = try XCTUnwrap(URL(string: "https://api.tangem.org/card"))

        return try XCTUnwrap(HTTPURLResponse(url: url, statusCode: statusCode, httpVersion: nil, headerFields: nil))
    }
}

// MARK: - Stubs

private final class NetworkServiceSpy: NetworkServiceProtocol {
    private struct State {
        var requestedPaths: [String] = []
        var requestedDataURLs: [URL] = []
    }

    private let responseJSON: String
    private let state = OSAllocatedUnfairLock(initialState: State())

    init(responseJSON: String) {
        self.responseJSON = responseJSON
    }

    var requestedPaths: [String] {
        state.withLock { $0.requestedPaths }
    }

    var requestedDataURLs: [URL] {
        state.withLock { $0.requestedDataURLs }
    }

    func request<T: Decodable>(_ endpoint: NetworkEndpoint) async throws(NetworkServiceError) -> T {
        state.withLock { $0.requestedPaths.append(endpoint.path) }

        do {
            return try JSONDecoder.tangemSdkDecoder.decode(T.self, from: Data(responseJSON.utf8))
        } catch {
            throw NetworkServiceError.mappingError(error)
        }
    }

    func requestData(request: URLRequest) async throws(NetworkServiceError) -> Data {
        state.withLock { state in
            if let url = request.url {
                state.requestedDataURLs.append(url)
            }
        }

        return Data([0x00])
    }
}
