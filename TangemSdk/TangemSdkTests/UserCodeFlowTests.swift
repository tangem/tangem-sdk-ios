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
        let screens = ResetPinService.State.allCases.map { $0.screenIdentifier }

        XCTAssertEqual(screens, [
            .resetCodesNewCode,
            .resetCodesScanResetCard,
            .resetCodesScanConfirmationCard,
            .resetCodesWriteResetCard,
            nil,
        ])
    }

    func testSupportIsAvailableOnlyWithHandler() {
        XCTAssertTrue(UserCodeFlow(usesNewFlow: true, supportHandler: HandlerMock(), analyticsHandler: nil).isSupportAvailable)
        XCTAssertFalse(UserCodeFlow(usesNewFlow: true, supportHandler: nil, analyticsHandler: nil).isSupportAvailable)
    }

    func testTapsMapToButtons() {
        let handler = HandlerMock()
        let flow = makeNewFlow(handler)

        flow.deliverTap(for: Result<String, TangemSdkError>.success("code"), on: .enterUserCode)
        flow.deliverTap(for: Result<String, TangemSdkError>.failure(.userForgotTheCode), on: .enterUserCode)
        flow.deliverTap(for: Result<Bool, TangemSdkError>.failure(.userCancelled), on: .resetCodesScanResetCard)
        flow.deliverTap(for: Result<Bool, TangemSdkError>.failure(.unknownError), on: .resetCodesScanResetCard)

        XCTAssertEqual(handler.events, [
            .buttonTapped(.continue, screen: .enterUserCode),
            .buttonTapped(.forgotCode, screen: .enterUserCode),
            .buttonTapped(.close, screen: .resetCodesScanResetCard),
        ])
    }

    func testSupportLogsTheTapAndOpensTheChat() {
        let handler = HandlerMock()
        let flow = makeNewFlow(handler)

        flow.openSupport(from: .resetCodesNewCode)

        XCTAssertEqual(handler.events, [.buttonTapped(.support, screen: .resetCodesNewCode)])
        XCTAssertEqual(handler.supportScreens, [.resetCodesNewCode])
    }

    func testFailureLoggingSkipsCancellation() {
        let handler = HandlerMock()
        let flow = makeNewFlow(handler)

        flow.logFailure(.userCancelled)
        flow.logFailure(.unknownError)
        flow.log(.resetCodesFinished)

        XCTAssertEqual(handler.events, [
            .resetCodesFailed(errorCode: TangemSdkError.unknownError.code),
            .resetCodesFinished,
        ])
    }

    func testOldFlowSendsNoEvents() {
        let handler = HandlerMock()
        let flow = UserCodeFlow(usesNewFlow: false, supportHandler: handler, analyticsHandler: handler)

        flow.deliverTap(for: Result<String, TangemSdkError>.success("code"), on: .enterUserCode)
        flow.deliver(.screenOpened(.enterUserCode))
        flow.log(.resetCodesFinished)

        XCTAssertTrue(handler.events.isEmpty)
    }

    private func makeNewFlow(_ handler: HandlerMock) -> UserCodeFlow {
        UserCodeFlow(usesNewFlow: true, supportHandler: handler, analyticsHandler: handler)
    }
}

@MainActor
private final class HandlerMock: TangemSdkSupportHandler, TangemSdkAnalyticsHandler {
    private(set) var events: [TangemSdkAnalyticsEvent] = []
    private(set) var supportScreens: [TangemSdkIdentifier.Screen] = []

    func openSupport(from screen: TangemSdkIdentifier.Screen) {
        supportScreens.append(screen)
    }

    func log(_ event: TangemSdkAnalyticsEvent) {
        events.append(event)
    }
}
