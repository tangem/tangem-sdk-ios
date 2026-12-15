//
//  UserCodeEdgeSpacesServicesTests.swift
//  TangemSdkTests
//
//  Created by [REDACTED_AUTHOR]
//  Copyright © 2026 Tangem AG. All rights reserved.
//

import Foundation
import XCTest
@testable import TangemSdk

final class UserCodeEdgeSpacesServicesTests: XCTestCase {
    func testResetPinServiceAcceptsEdgeSpacesWhenFlagOn() throws {
        var config = Config()
        config.keepsAccessCodeEdgeSpaces = true
        let service = ResetPinService(config: config)
        try service.setAccessCode(" 123")
        XCTAssertEqual(service.currentState, .needScanResetCard)
    }

    func testResetPinServiceTrimsWhenFlagOff() {
        let service = ResetPinService(config: Config())
        XCTAssertThrowsError(try service.setAccessCode(" 123")) { error in
            XCTAssertEqual((error as? TangemSdkError)?.code, TangemSdkError.accessCodeTooShort.code)
        }
    }

    func testResetPinServiceRejectsBlankCodeWhenFlagOn() {
        var config = Config()
        config.keepsAccessCodeEdgeSpaces = true
        let service = ResetPinService(config: config)
        XCTAssertThrowsError(try service.setAccessCode("     ")) { error in
            XCTAssertEqual((error as? TangemSdkError)?.code, TangemSdkError.accessCodeRequired.code)
        }
    }

    func testResetPinServiceStillTrimsPasscode() {
        var config = Config()
        config.keepsAccessCodeEdgeSpaces = true
        let service = ResetPinService(config: config)
        XCTAssertThrowsError(try service.setPasscode(" 123")) { error in
            XCTAssertEqual((error as? TangemSdkError)?.code, TangemSdkError.passcodeTooShort.code)
        }
    }

    func testBackupServiceAcceptsEdgeSpacesWhenFlagOn() async throws {
        let service = makeBackupService(keepsAccessCodeEdgeSpaces: true)
        try await service.setAccessCode(" 123")
        XCTAssertTrue(service.accessCodeIsSet)
    }

    func testBackupServiceTrimsWhenFlagOff() async {
        let service = makeBackupService(keepsAccessCodeEdgeSpaces: false)
        do {
            try await service.setAccessCode(" 123")
            XCTFail("A trimmed code is too short and must be rejected")
        } catch {
            XCTAssertEqual((error as? TangemSdkError)?.code, TangemSdkError.accessCodeTooShort.code)
        }
        XCTAssertFalse(service.accessCodeIsSet)
    }

    func testBackupServiceRejectsBlankCodeWhenFlagOn() async {
        let service = makeBackupService(keepsAccessCodeEdgeSpaces: true)
        do {
            try await service.setAccessCode("     ")
            XCTFail("A code of spaces only must be rejected")
        } catch {
            XCTAssertEqual((error as? TangemSdkError)?.code, TangemSdkError.accessCodeRequired.code)
        }
        XCTAssertFalse(service.accessCodeIsSet)
    }

    // MARK: - Helpers

    private func makeBackupService(keepsAccessCodeEdgeSpaces: Bool) -> BackupService {
        var config = Config()
        config.keepsAccessCodeEdgeSpaces = keepsAccessCodeEdgeSpaces
        return BackupService(
            sdk: TangemSdk(config: config),
            networkService: NetworkService(session: .shared, additionalHeaders: [:])
        )
    }
}
