//
//  ChangeUserCodeSuccessTests.swift
//  TangemSdkTests
//
//  Created by [REDACTED_AUTHOR]
//  Copyright © 2026 Tangem AG. All rights reserved.
//

import Foundation
import XCTest
@testable import TangemSdk

@MainActor
final class ChangeUserCodeSuccessTests: XCTestCase {
    func testSuccessShowsOnlyWhenOptedInWithTheNewFlow() {
        let cases: [(command: SetUserCodeCommand, flow: UserCodeFlow, showsSuccess: Bool)] = [
            (SetUserCodeCommand(accessCode: nil, showsSuccess: true), makeFlow(usesNewFlow: true), true),
            (SetUserCodeCommand(accessCode: nil, showsSuccess: true), makeFlow(usesNewFlow: false), false),
            (SetUserCodeCommand(accessCode: nil), makeFlow(usesNewFlow: true), false),
            (SetUserCodeCommand(passcode: nil), makeFlow(usesNewFlow: true), false),
        ]

        for (command, flow, showsSuccess) in cases {
            XCTAssertEqual(command.shouldShowSuccess(in: flow), showsSuccess)
        }
    }

    func testFailedPresentationFinishesTheSuccess() {
        let viewDelegate = DefaultSessionViewDelegate(reader: NFCReader(), style: TangemSdkStyle())
        let finished = expectation(description: "Success finished")
        let request = ResetCodesSuccessRequest(cardId: nil, userCodeFlow: makeFlow(usesNewFlow: true)) {
            finished.fulfill()
        }

        viewDelegate.setState(.changeUserCodeSuccess(request))
        let stateApplied = expectation(description: "State applied")
        DispatchQueue.main.async { stateApplied.fulfill() }
        wait(for: [stateApplied], timeout: 2)

        viewDelegate.presentationDidFail()

        wait(for: [finished], timeout: 2)
    }

    private func makeFlow(usesNewFlow: Bool) -> UserCodeFlow {
        UserCodeFlow(usesNewFlow: usesNewFlow, showsResetCodesIntro: false, supportHandler: nil, analyticsHandler: nil)
    }
}
