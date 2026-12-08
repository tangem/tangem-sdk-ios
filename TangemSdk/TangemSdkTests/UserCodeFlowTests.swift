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
        XCTAssertTrue(UserCodeFlow(usesNewFlow: true, showsResetCodesIntro: false, supportHandler: UserCodeHandlerMock(), analyticsHandler: nil).isSupportAvailable)
        XCTAssertFalse(UserCodeFlow(usesNewFlow: true, showsResetCodesIntro: false, supportHandler: nil, analyticsHandler: nil).isSupportAvailable)
    }

    func testEnterCodeScreenFlagIsIndependentOfTheFlow() {
        let flow = UserCodeFlow(
            usesNewFlow: false,
            showsResetCodesIntro: false,
            usesNewEnterCodeScreen: true,
            supportHandler: nil,
            analyticsHandler: nil
        )

        XCTAssertTrue(flow.usesNewEnterCodeScreen)
        XCTAssertFalse(flow.usesNewFlow)
        XCTAssertFalse(makeNewFlow(UserCodeHandlerMock()).usesNewEnterCodeScreen)
    }

    func testNewDesignFollowsTheFlowOrTheEnterCodeScreen() {
        let enterCodeOnly = UserCodeFlow(
            usesNewFlow: false,
            showsResetCodesIntro: false,
            usesNewEnterCodeScreen: true,
            supportHandler: nil,
            analyticsHandler: nil
        )

        XCTAssertTrue(enterCodeOnly.usesNewDesign(on: .enterUserCode))
        XCTAssertFalse(enterCodeOnly.usesNewDesign(on: .resetCodesNewCode))
        XCTAssertFalse(enterCodeOnly.usesNewDesign(on: nil))
        XCTAssertTrue(makeNewFlow(UserCodeHandlerMock()).usesNewDesign(on: .resetCodesNewCode))
    }

    func testTapsMapToButtons() {
        let handler = UserCodeHandlerMock()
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
        let handler = UserCodeHandlerMock()
        let flow = makeNewFlow(handler)

        flow.openSupport(from: .resetCodesNewCode)

        XCTAssertEqual(handler.events, [.buttonTapped(.support, screen: .resetCodesNewCode)])
        XCTAssertEqual(handler.supportScreens, [.resetCodesNewCode])
    }

    func testFailureLoggingSkipsCancellation() {
        let handler = UserCodeHandlerMock()
        let flow = makeNewFlow(handler)

        flow.logFailure(.userCancelled)
        flow.logFailure(.unknownError)
        flow.log(.resetCodesFinished)

        XCTAssertEqual(handler.events, [
            .resetCodesFailed(errorCode: TangemSdkError.unknownError.code),
            .resetCodesFinished,
        ])
    }

    func testEveryEventReachesTheHandlerWhateverTheFlow() {
        let handler = UserCodeHandlerMock()
        let flow = UserCodeFlow(usesNewFlow: false, showsResetCodesIntro: false, supportHandler: handler, analyticsHandler: handler)

        flow.deliverTap(for: Result<String, TangemSdkError>.success("code"), on: .enterUserCode)
        flow.deliver(.screenOpened(.enterUserCode))
        flow.deliver(.screenOpened(.resetCodesIntro))
        flow.log(.resetCodesFinished)

        XCTAssertEqual(handler.events, [
            .buttonTapped(.continue, screen: .enterUserCode),
            .screenOpened(.enterUserCode),
            .screenOpened(.resetCodesIntro),
            .resetCodesFinished,
        ])
    }

    func testPasswordManagerIsPassedThroughAndOnByDefault() {
        let flow = UserCodeFlow(
            usesNewFlow: false,
            showsResetCodesIntro: false,
            usesNewEnterCodeScreen: true,
            usesPasswordManager: false,
            supportHandler: nil,
            analyticsHandler: nil
        )

        XCTAssertFalse(flow.usesPasswordManager)
        XCTAssertTrue(makeNewFlow(UserCodeHandlerMock()).usesPasswordManager)
        XCTAssertTrue(Config().usesPasswordManager)
    }

    private func makeNewFlow(_ handler: UserCodeHandlerMock) -> UserCodeFlow {
        UserCodeFlow(usesNewFlow: true, showsResetCodesIntro: false, supportHandler: handler, analyticsHandler: handler)
    }
}
