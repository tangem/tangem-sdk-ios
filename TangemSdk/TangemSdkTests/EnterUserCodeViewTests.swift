//
//  EnterUserCodeViewTests.swift
//  TangemSdkTests
//
//  Created by [REDACTED_AUTHOR]
//  Copyright © 2026 Tangem AG. All rights reserved.
//

import Foundation
import XCTest
@testable import TangemSdk

@MainActor
final class EnterUserCodeViewTests: XCTestCase {
    func testForgotStartsTheResetOnlyWhenItIsAvailable() {
        let cases: [(availability: ForgotCodeAvailability, startsReset: Bool)] = [
            (.available, true),
            (.blocked(.noBackup), false),
            (.blocked(.recoveryDisabled), false),
            (.notOffered, false),
        ]

        for (availability, startsReset) in cases {
            var results: [Result<String, TangemSdkError>] = []
            let sut = makeView(forgotCodeAvailability: availability) { result, _ in results.append(result) }

            sut.forgot()

            if startsReset {
                guard case .failure(.userForgotTheCode) = results.first, results.count == 1 else {
                    XCTFail("Expected the reset to start for \(availability)")
                    continue
                }
            } else {
                XCTAssertTrue(results.isEmpty, "Expected no completion for \(availability)")
            }
        }
    }

    private func makeView(
        forgotCodeAvailability: ForgotCodeAvailability,
        completion: @escaping (Result<String, TangemSdkError>, TangemSdkIdentifier.InputMethod) -> Void
    ) -> EnterUserCodeView {
        EnterUserCodeView(
            title: "",
            subtitle: "",
            placeholder: "",
            forgotCodeAvailability: forgotCodeAvailability,
            showsEdgeSpacesHint: false,
            completion: completion
        )
    }
}
