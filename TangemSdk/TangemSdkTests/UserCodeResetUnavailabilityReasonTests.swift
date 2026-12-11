//
//  UserCodeResetUnavailabilityReasonTests.swift
//  TangemSdkTests
//
//  Created by [REDACTED_AUTHOR]
//  Copyright © 2026 Tangem AG. All rights reserved.
//

import Foundation
import XCTest
@testable import TangemSdk

final class UserCodeResetUnavailabilityReasonTests: XCTestCase {
    func testCardWithBackupAndRecoveryAllowedIsNotBlocked() throws {
        let card = try makeCard(backupStatus: .active(cardsCount: 2))

        XCTAssertNil(UserCodeResetUnavailabilityReason(card: card))
    }

    func testCardWithoutBackupIsBlocked() throws {
        let card = try makeCard(backupStatus: .noBackup)

        XCTAssertEqual(UserCodeResetUnavailabilityReason(card: card), .noBackup)
    }

    func testCardWithRecoveryTurnedOffIsBlocked() throws {
        let card = try makeCard(backupStatus: .active(cardsCount: 2), isUserCodeRecoveryAllowed: false)

        XCTAssertEqual(UserCodeResetUnavailabilityReason(card: card), .recoveryDisabled)
    }

    func testMissingBackupIsReportedBeforeRecoveryTurnedOff() throws {
        let card = try makeCard(backupStatus: .noBackup, isUserCodeRecoveryAllowed: false)

        XCTAssertEqual(UserCodeResetUnavailabilityReason(card: card), .noBackup)
    }

    func testOnlyResetErrorsMapToReasons() {
        XCTAssertEqual(UserCodeResetUnavailabilityReason(error: .noActiveBackup), .noBackup)
        XCTAssertEqual(UserCodeResetUnavailabilityReason(error: .notSupportedFirmwareVersion), .noBackup)
        XCTAssertEqual(UserCodeResetUnavailabilityReason(error: .userCodeRecoveryDisabled), .recoveryDisabled)
        XCTAssertNil(UserCodeResetUnavailabilityReason(error: .userCancelled))
        XCTAssertNil(UserCodeResetUnavailabilityReason(error: .nfcTimeout))
        XCTAssertNil(UserCodeResetUnavailabilityReason(error: .resetPinWrongCard(internalCode: TangemSdkError.noActiveBackup.code)))
    }

    private func makeCard(backupStatus: Card.BackupStatus, isUserCodeRecoveryAllowed: Bool = true) throws -> Card {
        var card = try Card.fixture()
        card.backupStatus = backupStatus
        card.userSettings.isUserCodeRecoveryAllowed = isUserCodeRecoveryAllowed
        return card
    }
}
