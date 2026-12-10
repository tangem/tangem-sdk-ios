//
//  AccessCodeAttemptTrackerTests.swift
//  TangemSdkTests
//
//  Created by [REDACTED_AUTHOR]
//  Copyright © 2026 Tangem AG. All rights reserved.
//

import Foundation
import XCTest
@testable import TangemSdk

final class AccessCodeAttemptTrackerTests: XCTestCase {
    func testVerdictNeedsASubmittedCode() {
        var tracker = AccessCodeAttemptTracker()

        XCTAssertNil(tracker.reject())
        XCTAssertNil(tracker.accept())
        XCTAssertFalse(tracker.hasRejectedAttempts)
    }

    func testAcceptedAttemptFollowsTheRejectedOnes() {
        var tracker = AccessCodeAttemptTracker()

        tracker.submit(inputMethod: .typed)
        XCTAssertEqual(tracker.reject(), 1)
        tracker.submit(inputMethod: .typed)
        XCTAssertEqual(tracker.reject(), 2)
        XCTAssertTrue(tracker.hasRejectedAttempts)
        tracker.submit(inputMethod: .autofill)

        let attempt = tracker.accept()

        XCTAssertEqual(attempt?.number, 3)
        XCTAssertEqual(attempt?.inputMethod, .autofill)
    }

    func testSubmittedCodeGetsOneVerdict() {
        var tracker = AccessCodeAttemptTracker()

        tracker.submit(inputMethod: .typed)
        XCTAssertEqual(tracker.reject(), 1)
        XCTAssertNil(tracker.reject())
        XCTAssertNil(tracker.accept())

        tracker.submit(inputMethod: .typed)
        let attempt = tracker.accept()

        XCTAssertEqual(attempt?.number, 2)
        XCTAssertEqual(attempt?.inputMethod, .typed)
        XCTAssertNil(tracker.accept())
    }

    func testAttemptsStartOverAfterTheCodeIsAccepted() {
        var tracker = AccessCodeAttemptTracker()

        tracker.submit(inputMethod: .typed)
        _ = tracker.reject()
        tracker.submit(inputMethod: .typed)
        _ = tracker.accept()
        XCTAssertFalse(tracker.hasRejectedAttempts)
        tracker.submit(inputMethod: .typed)

        let attempt = tracker.accept()

        XCTAssertEqual(attempt?.number, 1)
        XCTAssertEqual(attempt?.inputMethod, .typed)
    }

    func testDiscardDropsTheSubmittedCodeAndKeepsTheCount() {
        var tracker = AccessCodeAttemptTracker()

        tracker.submit(inputMethod: .typed)
        _ = tracker.reject()
        tracker.submit(inputMethod: .typed)
        tracker.discardSubmittedCode()

        XCTAssertNil(tracker.accept())
        XCTAssertTrue(tracker.hasRejectedAttempts)

        tracker.submit(inputMethod: .autofill)
        let attempt = tracker.accept()

        XCTAssertEqual(attempt?.number, 2)
        XCTAssertEqual(attempt?.inputMethod, .autofill)
    }

    func testResetDropsTheSubmittedCodeAndTheCount() {
        var tracker = AccessCodeAttemptTracker()

        tracker.submit(inputMethod: .typed)
        _ = tracker.reject()
        tracker.submit(inputMethod: .typed)
        tracker.reset()

        XCTAssertNil(tracker.accept())
        XCTAssertFalse(tracker.hasRejectedAttempts)
    }
}
