//
//  ForgotCodePolicyTests.swift
//  TangemSdkTests
//
//  Created by [REDACTED_AUTHOR]
//  Copyright © 2026 Tangem AG. All rights reserved.
//

import Foundation
import XCTest
@testable import TangemSdk

final class ForgotCodePolicyTests: XCTestCase {
    func testOldEnterCodeScreenOffersForgotOnlyForACardThatCanReset() throws {
        let policy = ForgotCodePolicy(usesNewEnterCodeScreen: false, alwaysShowsForgotCode: false)
        let cases: [(card: Card?, availability: ForgotCodeAvailability)] = [
            (nil, .notOffered),
            (try makeCard(backupStatus: .noBackup), .notOffered),
            (try makeCard(backupStatus: .active(cardsCount: 2)), .available),
            (try makeCard(backupStatus: .active(cardsCount: 2), isUserCodeRecoveryAllowed: false), .available),
        ]

        for (card, availability) in cases {
            XCTAssertEqual(policy.availability(for: card, codeType: .accessCode), availability)
        }
    }

    func testNewEnterCodeScreenOffersForgotWhereTheOldOneDoesAndNamesWhatBlocksTheReset() throws {
        let policy = ForgotCodePolicy(usesNewEnterCodeScreen: true, alwaysShowsForgotCode: false)
        let cases: [(card: Card?, availability: ForgotCodeAvailability)] = [
            (nil, .notOffered),
            (try makeCard(backupStatus: .noBackup), .notOffered),
            (try makeCard(backupStatus: .active(cardsCount: 2)), .available),
            (try makeCard(backupStatus: .active(cardsCount: 2), isUserCodeRecoveryAllowed: false), .blocked(.recoveryDisabled)),
        ]

        for (card, availability) in cases {
            XCTAssertEqual(policy.availability(for: card, codeType: .accessCode), availability)
        }
    }

    func testForgotShownEverywhereIsOfferedForAnyCardAndNamesWhatBlocksTheReset() throws {
        let policy = ForgotCodePolicy(usesNewEnterCodeScreen: true, alwaysShowsForgotCode: true)
        let cases: [(card: Card?, availability: ForgotCodeAvailability)] = [
            (nil, .available),
            (try makeCard(backupStatus: .noBackup), .blocked(.noBackup)),
            (try makeCard(backupStatus: .active(cardsCount: 2)), .available),
            (try makeCard(backupStatus: .active(cardsCount: 2), isUserCodeRecoveryAllowed: false), .blocked(.recoveryDisabled)),
        ]

        for (card, availability) in cases {
            XCTAssertEqual(policy.availability(for: card, codeType: .accessCode), availability)
        }
    }

    func testForgotShownEverywhereWorksOnlyWithTheNewEnterCodeScreen() throws {
        let policy = ForgotCodePolicy(usesNewEnterCodeScreen: false, alwaysShowsForgotCode: true)

        XCTAssertEqual(policy.availability(for: nil, codeType: .accessCode), .notOffered)
        XCTAssertEqual(policy.availability(for: try makeCard(backupStatus: .noBackup), codeType: .accessCode), .notOffered)
    }

    func testPasscodeScreenKeepsOfferingTheResetOnlyToCardsThatCanReset() throws {
        let policy = ForgotCodePolicy(usesNewEnterCodeScreen: true, alwaysShowsForgotCode: true)
        let cases: [(card: Card?, availability: ForgotCodeAvailability)] = [
            (nil, .notOffered),
            (try makeCard(backupStatus: .noBackup), .notOffered),
            (try makeCard(backupStatus: .active(cardsCount: 2)), .available),
            (try makeCard(backupStatus: .active(cardsCount: 2), isUserCodeRecoveryAllowed: false), .available),
        ]

        for (card, availability) in cases {
            XCTAssertEqual(policy.availability(for: card, codeType: .passcode), availability)
        }
    }

    func testScanErrorBlocksTheResetOnlyOnTheFirstScanOfTheNewEnterCodeScreen() {
        let policy = ForgotCodePolicy(usesNewEnterCodeScreen: true, alwaysShowsForgotCode: false)

        XCTAssertEqual(policy.resetUnavailabilityReason(for: .noActiveBackup, at: .needScanResetCard, codeType: .accessCode), .noBackup)
        XCTAssertEqual(policy.resetUnavailabilityReason(for: .userCodeRecoveryDisabled, at: .needScanResetCard, codeType: .accessCode), .recoveryDisabled)
        XCTAssertNil(policy.resetUnavailabilityReason(for: .nfcTimeout, at: .needScanResetCard, codeType: .accessCode))

        for state in ResetPinService.State.allCases where state != .needScanResetCard {
            XCTAssertNil(policy.resetUnavailabilityReason(for: .noActiveBackup, at: state, codeType: .accessCode))
            XCTAssertNil(policy.resetUnavailabilityReason(for: .userCodeRecoveryDisabled, at: state, codeType: .accessCode))
        }
    }

    func testScanErrorNeverBlocksThePasscodeReset() {
        let policy = ForgotCodePolicy(usesNewEnterCodeScreen: true, alwaysShowsForgotCode: true)

        for state in ResetPinService.State.allCases {
            XCTAssertNil(policy.resetUnavailabilityReason(for: .noActiveBackup, at: state, codeType: .passcode))
            XCTAssertNil(policy.resetUnavailabilityReason(for: .userCodeRecoveryDisabled, at: state, codeType: .passcode))
        }
    }

    func testScanErrorNeverBlocksTheResetWithTheOldEnterCodeScreen() {
        let policy = ForgotCodePolicy(usesNewEnterCodeScreen: false, alwaysShowsForgotCode: false)

        for state in ResetPinService.State.allCases {
            XCTAssertNil(policy.resetUnavailabilityReason(for: .noActiveBackup, at: state, codeType: .accessCode))
            XCTAssertNil(policy.resetUnavailabilityReason(for: .userCodeRecoveryDisabled, at: state, codeType: .accessCode))
        }
    }

    private func makeCard(backupStatus: Card.BackupStatus, isUserCodeRecoveryAllowed: Bool = true) throws -> Card {
        var card = try Card.fixture()
        card.backupStatus = backupStatus
        card.userSettings.isUserCodeRecoveryAllowed = isUserCodeRecoveryAllowed
        return card
    }
}
