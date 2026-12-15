//
//  ChangeUserCodeValidatorTests.swift
//  TangemSdkTests
//
//  Created by [REDACTED_AUTHOR]
//  Copyright © 2026 Tangem AG. All rights reserved.
//

import Foundation
import XCTest
@testable import TangemSdk

final class ChangeUserCodeValidatorTests: XCTestCase {
    func testFlagOnValidCodeWithLeadingSpaceIsMarked() {
        XCTAssertEqual(makeSUT(flag: true).validate(code: " 123", confirmation: " 123"), .valid(code: " 123", hasEdgeSpaces: true))
    }

    func testFlagOnInnerSpaceIsNotMarked() {
        XCTAssertEqual(makeSUT(flag: true).validate(code: "12 34", confirmation: "12 34"), .valid(code: "12 34", hasEdgeSpaces: false))
    }

    func testFlagOnBlankCodeIsEmpty() {
        XCTAssertEqual(makeSUT(flag: true).validate(code: "     ", confirmation: "     "), .empty)
    }

    func testCodeWithoutConfirmationIsEmpty() {
        XCTAssertEqual(makeSUT(flag: true).validate(code: " 1234", confirmation: ""), .empty)
    }

    func testFlagOnMismatch() {
        XCTAssertEqual(makeSUT(flag: true).validate(code: " 1234", confirmation: "1234"), .mismatch)
    }

    func testFlagOnTooShort() {
        XCTAssertEqual(makeSUT(flag: true).validate(code: " 12", confirmation: " 12"), .tooShort)
    }

    func testFlagOffTrimsAndNeverMarks() {
        XCTAssertEqual(makeSUT(flag: false).validate(code: " 1234 ", confirmation: " 1234 "), .valid(code: "1234", hasEdgeSpaces: false))
        XCTAssertEqual(makeSUT(flag: false).validate(code: " 123", confirmation: " 123"), .tooShort)
    }

    func testPasscodeTrimsWhenFlagOn() {
        XCTAssertEqual(makeSUT(flag: true, type: .passcode).validate(code: " 1234", confirmation: " 1234"), .valid(code: "1234", hasEdgeSpaces: false))
    }

    func testFirstSubmitWithEdgeSpaceShowsWarning() {
        XCTAssertEqual(makeSUT(flag: true).submit(code: " 1234", confirmation: " 1234", warnedCode: nil), .showEdgeSpacesWarning)
    }

    func testSecondSubmitWithSameCodeProceeds() {
        XCTAssertEqual(makeSUT(flag: true).submit(code: " 1234", confirmation: " 1234", warnedCode: " 1234"), .proceed(code: " 1234"))
    }

    func testSubmitAfterCodeChangedWarnsAgain() {
        XCTAssertEqual(makeSUT(flag: true).submit(code: "1234 ", confirmation: "1234 ", warnedCode: " 1234"), .showEdgeSpacesWarning)
    }

    func testSubmitWithoutEdgeSpaceProceedsAtOnce() {
        XCTAssertEqual(makeSUT(flag: true).submit(code: "12 34", confirmation: "12 34", warnedCode: nil), .proceed(code: "12 34"))
    }

    func testSubmitWithFlagOffProceedsWithTrimmedCode() {
        XCTAssertEqual(makeSUT(flag: false).submit(code: " 1234 ", confirmation: " 1234 ", warnedCode: nil), .proceed(code: "1234"))
    }

    func testSubmitOfInvalidCodeIsBlocked() {
        XCTAssertEqual(makeSUT(flag: true).submit(code: " 1234", confirmation: "1234", warnedCode: " 1234"), .blocked)
        XCTAssertEqual(makeSUT(flag: true).submit(code: " 12", confirmation: " 12", warnedCode: nil), .blocked)
    }

    private func makeSUT(flag: Bool, type: UserCodeType = .accessCode) -> ChangeUserCodeValidator {
        ChangeUserCodeValidator(type: type, normalizer: UserCodeNormalizer(keepsAccessCodeEdgeSpaces: flag))
    }
}
