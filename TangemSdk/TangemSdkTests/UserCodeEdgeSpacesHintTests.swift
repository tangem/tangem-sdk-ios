//
//  UserCodeEdgeSpacesHintTests.swift
//  TangemSdkTests
//
//  Created by [REDACTED_AUTHOR]
//  Copyright © 2026 Tangem AG. All rights reserved.
//

import Foundation
import XCTest
@testable import TangemSdk

final class UserCodeEdgeSpacesHintTests: XCTestCase {
    func testAccessCodeWithEdgeSpaceIsTracked() {
        var sut = makeSUT()
        sut.track(.success("1234 "), type: .accessCode)
        XCTAssertTrue(sut.hasEdgeSpaces(for: .accessCode))
    }

    func testAccessCodeWithEdgeSpaceIsNotReportedForPasscode() {
        var sut = makeSUT()
        sut.track(.success(" 1234"), type: .accessCode)
        XCTAssertFalse(sut.hasEdgeSpaces(for: .passcode))
    }

    func testPasscodeWithEdgeSpaceIsNotTracked() {
        var sut = makeSUT()
        sut.track(.success(" 1234"), type: .passcode)
        XCTAssertFalse(sut.hasEdgeSpaces(for: .passcode))
        XCTAssertFalse(sut.hasEdgeSpaces(for: .accessCode))
    }

    func testCodeWithoutEdgeSpaceIsNotTracked() {
        var sut = makeSUT()
        sut.track(.success("12 34"), type: .accessCode)
        XCTAssertFalse(sut.hasEdgeSpaces(for: .accessCode))
    }

    func testLaterCodeWithoutEdgeSpaceReplacesEarlierOne() {
        var sut = makeSUT()
        sut.track(.success(" 1234"), type: .accessCode)
        sut.track(.success("1234"), type: .accessCode)
        XCTAssertFalse(sut.hasEdgeSpaces(for: .accessCode))
    }

    func testCancelledRequestForgetsTheSubmittedCode() {
        var sut = makeSUT()
        sut.track(.success(" 1234"), type: .accessCode)
        sut.track(.failure(.userCancelled), type: .accessCode)
        XCTAssertFalse(sut.hasEdgeSpaces(for: .accessCode))
    }

    func testNothingIsReportedWithoutSubmittedCode() {
        XCTAssertFalse(makeSUT().hasEdgeSpaces(for: .accessCode))
    }

    func testNothingIsTrackedWhenFlagOff() {
        var sut = makeSUT(keepsAccessCodeEdgeSpaces: false)
        sut.track(.success(" 1234"), type: .accessCode)
        XCTAssertFalse(sut.hasEdgeSpaces(for: .accessCode))
    }

    @MainActor
    func testEnterCodeResultIsNormalizedAndTracked() {
        let flow = UserCodeFlow(
            usesNewFlow: false,
            showsResetCodesIntro: false,
            keepsAccessCodeEdgeSpaces: true,
            supportHandler: nil,
            analyticsHandler: nil
        )
        var submittedCodes: [String] = []
        let accessCodeRequest = UserCodeRequest(type: .accessCode, userCodeFlow: flow) { result in
            submittedCodes.append((try? result.get()) ?? "")
        }
        let passcodeRequest = UserCodeRequest(type: .passcode, userCodeFlow: flow) { result in
            submittedCodes.append((try? result.get()) ?? "")
        }
        let sut = MainViewModel(viewState: .scan)

        sut.handleEnterCodeResult(request: accessCodeRequest, result: .success(" 1234 "), inputMethod: .typed)
        XCTAssertTrue(sut.showsEdgeSpacesHint(for: accessCodeRequest))
        XCTAssertFalse(sut.showsEdgeSpacesHint(for: passcodeRequest))

        sut.handleEnterCodeResult(request: passcodeRequest, result: .success(" 5678 "), inputMethod: .typed)
        XCTAssertEqual(submittedCodes, [" 1234 ", "5678"])
    }

    private func makeSUT(keepsAccessCodeEdgeSpaces: Bool = true) -> UserCodeEdgeSpacesTracker {
        UserCodeEdgeSpacesTracker(keepsAccessCodeEdgeSpaces: keepsAccessCodeEdgeSpaces)
    }
}
