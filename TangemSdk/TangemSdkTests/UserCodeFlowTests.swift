//
//  UserCodeFlowTests.swift
//  TangemSdkTests
//
//  Created by [REDACTED_AUTHOR]
//  Copyright © 2026 Tangem AG. All rights reserved.
//

import Foundation
import XCTest
@testable import TangemSdk

@MainActor
final class UserCodeFlowTests: XCTestCase {
    func testResetStateMapsToScreen() {
        let screens = ResetPinService.State.allCases.map { $0.sdkScreen }

        XCTAssertEqual(screens, [
            .resetCodesNewCode,
            .resetCodesScanResetCard,
            .resetCodesScanConfirmationCard,
            .resetCodesWriteResetCard,
            nil,
        ])
    }

    func testSupportIsAvailableOnlyWithHandler() {
        XCTAssertTrue(UserCodeFlow(usesNewFlow: true, supportHandler: HandlerMock()).isSupportAvailable)
        XCTAssertFalse(UserCodeFlow(usesNewFlow: true, supportHandler: nil).isSupportAvailable)
    }

    func testSupportOpensWithTheTappedScreen() {
        let handler = HandlerMock()
        let flow = UserCodeFlow(usesNewFlow: false, supportHandler: handler)

        flow.openSupport(from: .resetCodesNewCode)

        XCTAssertEqual(handler.supportScreens, [.resetCodesNewCode])
    }
}

@MainActor
private final class HandlerMock: TangemSdkSupportHandler {
    private(set) var supportScreens: [TangemSdkScreen] = []

    func openSupport(from screen: TangemSdkScreen) {
        supportScreens.append(screen)
    }
}
