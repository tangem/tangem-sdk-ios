//
//  UserCodeInputMethodDetectorTests.swift
//  TangemSdkTests
//
//  Created by [REDACTED_AUTHOR]
//  Copyright © 2026 Tangem AG. All rights reserved.
//

import Foundation
import XCTest
@testable import TangemSdk

final class UserCodeInputMethodDetectorTests: XCTestCase {
    func testCharacterAddedToTextIsTyped() {
        XCTAssertEqual(inputMethod(from: "", to: "s"), .typed)
        XCTAssertEqual(inputMethod(from: "se", to: "sec"), .typed)
    }

    func testRepeatedCharacterIsTyped() {
        XCTAssertEqual(inputMethod(from: "1", to: "11"), .typed)
        XCTAssertEqual(inputMethod(from: "11", to: "111"), .typed)
    }

    func testCodeThatFillsEmptyFieldAtOnceIsAutofill() {
        XCTAssertEqual(inputMethod(from: "", to: "secret"), .autofill)
    }

    func testCodeThatReplacesTypedTextAtOnceIsAutofill() {
        XCTAssertEqual(inputMethod(from: "ab", to: "secret"), .autofill)
    }

    func testCodeThatReplacesTypedTextWithoutGrowingIsAutofill() {
        XCTAssertEqual(inputMethod(from: "123456", to: "9876"), .autofill)
        XCTAssertEqual(inputMethod(from: "123", to: "987"), .autofill)
    }

    func testTextAddedAtOnceToTypedTextIsAutofill() {
        XCTAssertEqual(inputMethod(from: "se", to: "secret"), .autofill)
        XCTAssertEqual(inputMethod(from: "st", to: "secret"), .autofill)
    }

    func testCharacterEditedInAutofilledCodeIsTyped() {
        XCTAssertEqual(inputMethod(from: "secret", to: "secret1"), .typed)
        XCTAssertEqual(inputMethod(from: "secret", to: "secre"), .typed)
    }

    func testCharacterEditedInTheMiddleIsTyped() {
        XCTAssertEqual(inputMethod(from: "secret", to: "sexret"), .typed)
        XCTAssertEqual(inputMethod(from: "secret", to: "secxret"), .typed)
        XCTAssertEqual(inputMethod(from: "secret", to: "seret"), .typed)
    }

    func testRemovingSeveralCharactersAtOnceIsTyped() {
        XCTAssertEqual(inputMethod(from: "secret", to: "se"), .typed)
        XCTAssertEqual(inputMethod(from: "secret", to: ""), .typed)
    }

    private func inputMethod(from oldText: String, to newText: String) -> TangemSdkIdentifier.InputMethod {
        UserCodeInputMethodDetector.inputMethod(from: oldText, to: newText)
    }
}
