//
//  OnlineAttestationTimeoutTests.swift
//  TangemSdk
//
//  Created by [REDACTED_AUTHOR]
//  Copyright © 2026 Tangem AG. All rights reserved.
//

import XCTest
import os
@testable import TangemSdk

class OnlineAttestationTimeoutTests: XCTestCase {
    func testAttestationWithoutTimeoutReturnsResponse() async throws {
        let service = OnlineAttestationServiceSpy(behavior: .responding)

        let response = try await service.attestCard(timeout: nil)

        XCTAssertEqual(response.issuerSignature, Data([0x01]))
    }

    func testAttestationWithinTimeoutReturnsResponse() async throws {
        let service = OnlineAttestationServiceSpy(behavior: .responding)

        let response = try await service.attestCard(timeout: .seconds(60))

        XCTAssertEqual(response.issuerSignature, Data([0x01]))
    }

    func testAttestationOverTimeoutFailsAsTimedOutURLSessionErrorAndIsCancelled() async {
        let cancellation = expectation(description: "The timed out attestation is cancelled")
        let service = OnlineAttestationServiceSpy(behavior: .hangingUntilCancelled(onCancel: { cancellation.fulfill() }))

        await assertTimesOut(service)

        await fulfillment(of: [cancellation], timeout: 5)
    }

    func testAttestationIgnoringCancellationStillTimesOut() async {
        let service = OnlineAttestationServiceSpy(behavior: .ignoringCancellation)

        await assertTimesOut(service)

        service.release()
    }

    func testCancelledAttestationWithTimeoutFailsAsCancelledURLSessionError() async {
        let service = OnlineAttestationServiceSpy(behavior: .ignoringCancellation)
        let task = Task {
            try await service.attestCard(timeout: .seconds(60))
        }

        task.cancel()

        do {
            _ = try await task.value
            XCTFail("A cancelled attestation should fail")
        } catch NetworkServiceError.urlSessionError(let error) {
            XCTAssertEqual((error as? URLError)?.code, .cancelled)
        } catch {
            XCTFail("Unexpected error \(error)")
        }

        service.release()
    }
}

// MARK: - Helpers

private extension OnlineAttestationTimeoutTests {
    func assertTimesOut(_ service: OnlineAttestationServiceSpy, file: StaticString = #filePath, line: UInt = #line) async {
        do {
            _ = try await service.attestCard(timeout: .milliseconds(10))
            XCTFail("A hanging attestation should time out", file: file, line: line)
        } catch NetworkServiceError.urlSessionError(let error) {
            XCTAssertEqual((error as? URLError)?.code, .timedOut, file: file, line: line)
        } catch {
            XCTFail("Unexpected error \(error)", file: file, line: line)
        }
    }
}

// MARK: - Stubs

private final class OnlineAttestationServiceSpy: OnlineAttestationService {
    enum Behavior {
        case responding
        case hangingUntilCancelled(onCancel: () -> Void)
        case ignoringCancellation
    }

    private struct Gate {
        var continuation: CheckedContinuation<Void, Never>?
        var isReleased = false
    }

    private let behavior: Behavior
    private let gate = OSAllocatedUnfairLock(initialState: Gate())

    init(behavior: Behavior) {
        self.behavior = behavior
    }

    func attestCard() async throws -> OnlineAttestationResponse {
        switch behavior {
        case .responding:
            break
        case .hangingUntilCancelled(let onCancel):
            do {
                try await Task.sleep(for: .seconds(3600))
            } catch {
                onCancel()
                throw error
            }
        case .ignoringCancellation:
            await withCheckedContinuation { continuation in
                let isReleased = gate.withLock { gate in
                    gate.continuation = continuation

                    return gate.isReleased
                }

                if isReleased {
                    continuation.resume()
                }
            }
        }

        return OnlineAttestationResponse(manufacturerSignature: nil, issuerSignature: Data([0x01]))
    }

    func release() {
        let continuation = gate.withLock { gate in
            gate.isReleased = true

            return gate.continuation
        }

        continuation?.resume()
    }
}
