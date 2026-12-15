//
//  UserCodeNormalizerTests.swift
//  TangemSdkTests
//
//  Created by [REDACTED_AUTHOR]
//  Copyright © 2026 Tangem AG. All rights reserved.
//

import Foundation
import XCTest
@testable import TangemSdk

final class UserCodeNormalizerTests: XCTestCase {
    func testFlagOffTrimsBothTypes() {
        let sut = UserCodeNormalizer(keepsAccessCodeEdgeSpaces: false)
        XCTAssertEqual(sut.normalize(" 1234 ", type: .accessCode), "1234")
        XCTAssertEqual(sut.normalize(" 1234 ", type: .passcode), "1234")
        XCTAssertFalse(sut.hasEdgeWhitespace(" 1234", type: .accessCode))
    }

    func testFlagOnKeepsAccessCodeAsTyped() {
        let sut = UserCodeNormalizer(keepsAccessCodeEdgeSpaces: true)
        XCTAssertEqual(sut.normalize(" 12 34\t", type: .accessCode), " 12 34\t")
        XCTAssertEqual(sut.normalize(" 1234 ", type: .passcode), "1234")
    }

    func testFlagOnBlankAccessCodeIsEmpty() {
        let sut = UserCodeNormalizer(keepsAccessCodeEdgeSpaces: true)
        XCTAssertEqual(sut.normalize("  \n ", type: .accessCode), "")
        XCTAssertTrue(sut.isBlank("  \n "))
        XCTAssertFalse(sut.hasEdgeWhitespace("    ", type: .accessCode))
    }

    func testEdgeWhitespaceDetection() {
        let sut = UserCodeNormalizer(keepsAccessCodeEdgeSpaces: true)
        XCTAssertTrue(sut.hasEdgeWhitespace(" 1234", type: .accessCode))
        XCTAssertTrue(sut.hasEdgeWhitespace("1234\u{00A0}", type: .accessCode))
        XCTAssertFalse(sut.hasEdgeWhitespace("12 34", type: .accessCode))
        XCTAssertFalse(sut.hasEdgeWhitespace(" 1234", type: .passcode))
    }

    func testConfigFlagIsOffByDefault() {
        XCTAssertFalse(Config().keepsAccessCodeEdgeSpaces)
    }

    @MainActor
    func testFlowCarriesTheFlag() {
        let flow = UserCodeFlow(usesNewFlow: false, showsResetCodesIntro: false, keepsAccessCodeEdgeSpaces: true, supportHandler: nil, analyticsHandler: nil)
        XCTAssertTrue(flow.keepsAccessCodeEdgeSpaces)
        XCTAssertFalse(UserCodeFlow(usesNewFlow: false, showsResetCodesIntro: false, supportHandler: nil, analyticsHandler: nil).keepsAccessCodeEdgeSpaces)
    }
}
