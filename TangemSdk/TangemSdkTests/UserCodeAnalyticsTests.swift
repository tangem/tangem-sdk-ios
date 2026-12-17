//
//  UserCodeAnalyticsTests.swift
//  TangemSdkTests
//
//  Created by [REDACTED_AUTHOR]
//  Copyright © 2026 Tangem AG. All rights reserved.
//

import Foundation
import XCTest
@testable import TangemSdk

@MainActor
final class UserCodeAnalyticsTests: XCTestCase {
    func testTapsMapToButtons() {
        let handler = UserCodeHandlerMock()
        let analytics = UserCodeAnalytics(handler: handler)

        analytics.deliverTap(for: Result<String, TangemSdkError>.success("code"), on: .enterUserCode)
        analytics.deliverTap(for: Result<String, TangemSdkError>.failure(.userForgotTheCode), on: .enterUserCode)
        analytics.deliverTap(for: Result<Bool, TangemSdkError>.failure(.userCancelled), on: .resetCodesScanResetCard)
        analytics.deliverTap(for: Result<Bool, TangemSdkError>.failure(.unknownError), on: .resetCodesScanResetCard)

        XCTAssertEqual(handler.events, [
            .buttonTapped(.continue, screen: .enterUserCode),
            .buttonTapped(.forgotCode, screen: .enterUserCode),
            .buttonTapped(.close, screen: .resetCodesScanResetCard),
        ])
    }

    func testScanFailuresMapToOutcomes() {
        let handler = UserCodeHandlerMock()
        let analytics = UserCodeAnalytics(handler: handler)

        analytics.logScanFailure(.userCancelled, on: .resetCodesScanResetCard)
        analytics.logScanFailure(.nfcTimeout, on: .resetCodesScanConfirmationCard)
        analytics.logScanFailure(.readerSessionInvalidationErrorSessionTimeout, on: .resetCodesWriteResetCard)
        analytics.logScanFailure(.unknownError, on: .resetCodesWriteResetCard)
        analytics.log(.resetCodesFinished)

        XCTAssertEqual(handler.events, [
            .resetCodesScanCancelled(screen: .resetCodesScanResetCard),
            .resetCodesScanTimedOut(screen: .resetCodesScanConfirmationCard),
            .resetCodesScanTimedOut(screen: .resetCodesWriteResetCard),
            .resetCodesScanFailed(errorCode: TangemSdkError.unknownError.code, screen: .resetCodesWriteResetCard),
            .resetCodesFinished,
        ])
    }

    func testSubmittedCodeReportsItsInputMethodInsteadOfTheTap() {
        let handler = UserCodeHandlerMock()
        let analytics = UserCodeAnalytics(handler: handler)

        analytics.deliverEnterCodeResult(.success("code"), type: .accessCode, inputMethod: .autofill)

        XCTAssertEqual(handler.events, [.userCodeSubmitted(inputMethod: .autofill)])
    }

    func testTheNewCodeScreenOfAnAccessCodeChangeIsLogged() {
        let handler = UserCodeHandlerMock()
        let analytics = UserCodeAnalytics(handler: handler)

        analytics.deliverScreenOpened(.changeUserCodeNewCode, codeType: .accessCode)

        XCTAssertEqual(handler.events, [.screenOpened(.changeUserCodeNewCode)])
    }

    func testTheNewCodeScreenOfAPasscodeChangeIsNotLogged() {
        let handler = UserCodeHandlerMock()
        let analytics = UserCodeAnalytics(handler: handler)

        analytics.deliverScreenOpened(.changeUserCodeNewCode, codeType: .passcode)

        XCTAssertEqual(handler.events, [])
    }

    func testAttemptsAreCountedUntilTheCodeIsAccepted() {
        let handler = UserCodeHandlerMock()
        let analytics = UserCodeAnalytics(handler: handler)

        analytics.deliverScreenOpened(.enterUserCode, codeType: .accessCode)
        analytics.deliverEnterCodeResult(.success("wrong"), type: .accessCode, inputMethod: .typed)
        analytics.logRejectedCode(of: .accessCode)
        analytics.deliverScreenOpened(.enterUserCode, codeType: .accessCode)
        analytics.deliverEnterCodeResult(.success("code"), type: .accessCode, inputMethod: .autofill)
        analytics.logAcceptedAccessCode()

        XCTAssertEqual(handler.events, [
            .screenOpened(.enterUserCode),
            .userCodeSubmitted(inputMethod: .typed),
            .userCodeRejected(attempt: 1),
            .userCodeSubmitted(inputMethod: .autofill),
            .userCodeAccepted(attempt: 2, inputMethod: .autofill),
        ])
    }

    func testAttemptsStartOverAfterTheCodeIsAccepted() {
        let handler = UserCodeHandlerMock()
        let analytics = UserCodeAnalytics(handler: handler)

        analytics.deliverEnterCodeResult(.success("wrong"), type: .accessCode, inputMethod: .typed)
        analytics.logRejectedCode(of: .accessCode)
        analytics.deliverEnterCodeResult(.success("code"), type: .accessCode, inputMethod: .typed)
        analytics.logAcceptedAccessCode()
        analytics.deliverScreenOpened(.enterUserCode, codeType: .accessCode)
        analytics.deliverEnterCodeResult(.success("code"), type: .accessCode, inputMethod: .typed)
        analytics.logAcceptedAccessCode()

        XCTAssertEqual(handler.events.suffix(3), [
            .screenOpened(.enterUserCode),
            .userCodeSubmitted(inputMethod: .typed),
            .userCodeAccepted(attempt: 1, inputMethod: .typed),
        ])
    }

    func testLeavingTheEnterCodeScreenStartsAttemptsOver() {
        let handler = UserCodeHandlerMock()
        let analytics = UserCodeAnalytics(handler: handler)

        analytics.deliverEnterCodeResult(.success("wrong"), type: .accessCode, inputMethod: .typed)
        analytics.logRejectedCode(of: .accessCode)
        analytics.deliverEnterCodeResult(.failure(.userForgotTheCode), type: .accessCode, inputMethod: .typed)
        analytics.deliverScreenOpened(.enterUserCode, codeType: .accessCode)
        analytics.deliverEnterCodeResult(.success("code"), type: .accessCode, inputMethod: .typed)
        analytics.logAcceptedAccessCode()

        XCTAssertEqual(handler.events.suffix(4), [
            .buttonTapped(.forgotCode, screen: .enterUserCode),
            .screenOpened(.enterUserCode),
            .userCodeSubmitted(inputMethod: .typed),
            .userCodeAccepted(attempt: 1, inputMethod: .typed),
        ])
    }

    func testVerdictIsLoggedOnlyForTheSubmittedCode() {
        let handler = UserCodeHandlerMock()
        let analytics = UserCodeAnalytics(handler: handler)

        analytics.logRejectedCode(of: .accessCode)
        analytics.logAcceptedAccessCode()
        analytics.deliverEnterCodeResult(.success("code"), type: .accessCode, inputMethod: .typed)
        analytics.logRejectedCode(of: .passcode)

        XCTAssertEqual(handler.events, [.userCodeSubmitted(inputMethod: .typed)])
    }

    func testPasscodeReportsOnlyTheTap() {
        let handler = UserCodeHandlerMock()
        let analytics = UserCodeAnalytics(handler: handler)

        analytics.deliverEnterCodeResult(.success("passcode"), type: .passcode, inputMethod: .typed)
        analytics.logRejectedCode(of: .passcode)
        analytics.logAcceptedAccessCode()

        XCTAssertEqual(handler.events, [.buttonTapped(.continue, screen: .enterUserCode)])
    }

    func testPasscodeKeepsTheSubmittedAccessCode() {
        let handler = UserCodeHandlerMock()
        let analytics = UserCodeAnalytics(handler: handler)

        analytics.deliverEnterCodeResult(.success("code"), type: .accessCode, inputMethod: .autofill)
        analytics.deliverEnterCodeResult(.success("passcode"), type: .passcode, inputMethod: .typed)
        analytics.logAcceptedAccessCode()

        XCTAssertEqual(handler.events.suffix(1), [.userCodeAccepted(attempt: 1, inputMethod: .autofill)])
    }

    func testRejectedCodeIsLoggedOnce() {
        let handler = UserCodeHandlerMock()
        let analytics = UserCodeAnalytics(handler: handler)

        analytics.deliverEnterCodeResult(.success("wrong"), type: .accessCode, inputMethod: .typed)
        analytics.logRejectedCode(of: .accessCode)
        analytics.logRejectedCode(of: .accessCode)

        XCTAssertEqual(handler.events, [
            .userCodeSubmitted(inputMethod: .typed),
            .userCodeRejected(attempt: 1),
        ])
    }

    func testAcceptedCodeIsLoggedOnce() {
        let handler = UserCodeHandlerMock()
        let analytics = UserCodeAnalytics(handler: handler)

        analytics.deliverEnterCodeResult(.success("code"), type: .accessCode, inputMethod: .typed)
        analytics.logAcceptedAccessCode()
        analytics.logAcceptedAccessCode()

        XCTAssertEqual(handler.events, [
            .userCodeSubmitted(inputMethod: .typed),
            .userCodeAccepted(attempt: 1, inputMethod: .typed),
        ])
    }

    func testDiscardedCodeGetsNoVerdict() {
        let handler = UserCodeHandlerMock()
        let analytics = UserCodeAnalytics(handler: handler)

        analytics.deliverEnterCodeResult(.success("code"), type: .accessCode, inputMethod: .typed)
        analytics.discardSubmittedCode()
        analytics.logRejectedCode(of: .accessCode)
        analytics.logAcceptedAccessCode()
        analytics.deliverEnterCodeResult(.success("code"), type: .accessCode, inputMethod: .autofill)
        analytics.logAcceptedAccessCode()

        XCTAssertEqual(handler.events, [
            .userCodeSubmitted(inputMethod: .typed),
            .userCodeSubmitted(inputMethod: .autofill),
            .userCodeAccepted(attempt: 1, inputMethod: .autofill),
        ])
    }

    func testDiscardedCodeKeepsTheAttemptCount() {
        let handler = UserCodeHandlerMock()
        let analytics = UserCodeAnalytics(handler: handler)

        analytics.deliverEnterCodeResult(.success("wrong"), type: .accessCode, inputMethod: .typed)
        analytics.logRejectedCode(of: .accessCode)
        analytics.deliverEnterCodeResult(.success("code"), type: .accessCode, inputMethod: .typed)
        analytics.discardSubmittedCode()
        analytics.deliverEnterCodeResult(.success("code"), type: .accessCode, inputMethod: .typed)
        analytics.logAcceptedAccessCode()

        XCTAssertEqual(handler.events.suffix(2), [
            .userCodeSubmitted(inputMethod: .typed),
            .userCodeAccepted(attempt: 2, inputMethod: .typed),
        ])
    }
}
