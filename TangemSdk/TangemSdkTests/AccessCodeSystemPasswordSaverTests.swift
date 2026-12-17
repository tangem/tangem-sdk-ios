//
//  AccessCodeSystemPasswordSaverTests.swift
//  TangemSdkTests
//
//  Created by [REDACTED_AUTHOR]
//  Copyright © 2026 Tangem AG. All rights reserved.
//

import Foundation
import os
import Testing
@testable import TangemSdk

@Suite("Device of the saved access code")
struct AccessCodeSystemPasswordSaverTests {
    private let productTypes: [ProductType] = [.any, .card, .ring]
    private let cardId = "BA01000000045060"

    @Test("A ring batch makes a ring whatever product the session is for")
    func ringBatch() {
        for productType in productTypes {
            #expect(userName(productType: productType, batchId: "BA01") == "Tangem Ring ••5060", "\(productType)")
        }
    }

    @Test("Any other batch makes a card whatever product the session is for")
    func cardBatch() {
        for productType in productTypes {
            #expect(userName(productType: productType, batchId: "AC17") == "Tangem ••5060", "\(productType)")
        }
    }

    @Test("Without a batch the device follows the product the session is for")
    func noBatch() {
        let expectedUserNames: [(ProductType, String)] = [
            (.ring, "Tangem Ring ••5060"),
            (.card, "Tangem ••5060"),
            (.any, "Tangem ••5060"),
        ]

        for (productType, expected) in expectedUserNames {
            #expect(userName(productType: productType, batchId: nil) == expected, "\(productType)")
        }
    }
}

@Suite("Password manager gate of the saved access code")
struct AccessCodeSystemPasswordSaverGateTests {
    private let expectedDomain = "tangem.com"

    @Test("A new code is saved only while the password manager is used, whatever the reset intro is", arguments: [true, false])
    func creation(showsResetCodesIntro: Bool) {
        #expect(savedDomain(reason: .creation, usesPasswordManager: true, showsResetCodesIntro: showsResetCodesIntro) == expectedDomain)
        #expect(savedDomain(reason: .creation, usesPasswordManager: false, showsResetCodesIntro: showsResetCodesIntro) == nil)
    }

    @Test("A reset code is saved only together with the reset intro, whatever the password manager use is", arguments: [true, false])
    func reset(usesPasswordManager: Bool) {
        #expect(savedDomain(reason: .reset, usesPasswordManager: usesPasswordManager, showsResetCodesIntro: true) == expectedDomain)
        #expect(savedDomain(reason: .reset, usesPasswordManager: usesPasswordManager, showsResetCodesIntro: false) == nil)
    }

    @Test("Nothing is saved without a domain", arguments: [AccessCodeSystemPasswordSaver.Reason.creation, .reset])
    func noDomain(reason: AccessCodeSystemPasswordSaver.Reason) {
        var config = Config()
        config.passwordManagerDomain = nil
        config.usesPasswordManager = true
        config.showsResetCodesIntro = true

        #expect(AccessCodeSystemPasswordSaver(config: config, reason: reason).domain == nil)
    }

    private func savedDomain(
        reason: AccessCodeSystemPasswordSaver.Reason,
        usesPasswordManager: Bool,
        showsResetCodesIntro: Bool
    ) -> String? {
        var config = Config()
        config.passwordManagerDomain = expectedDomain
        config.usesPasswordManager = usesPasswordManager
        config.showsResetCodesIntro = showsResetCodesIntro

        return AccessCodeSystemPasswordSaver(config: config, reason: reason).domain
    }
}

@Suite("Save request of the saved access code")
@MainActor
struct AccessCodeSystemPasswordSaverRequestTests {
    private static let reasons: [AccessCodeSystemPasswordSaver.Reason] = [.creation, .reset]

    @Test("The save is reported before the code is handed to the password manager", arguments: reasons)
    func saveRequested(reason: AccessCodeSystemPasswordSaver.Reason) async {
        let store = StoreSpy()
        let sut = makeSUT(reason: reason, isEnabled: true, store: store)

        await sut.save("123456", cardId: "AB01000000045060", batchId: "AC17") { store.recordRequest() }

        #expect(store.requestsAtSave == [1])
        #expect(store.requests == 1)
    }

    @Test("Nothing is reported while the code is not saved", arguments: reasons)
    func saveNotRequested(reason: AccessCodeSystemPasswordSaver.Reason) async {
        let store = StoreSpy()
        let sut = makeSUT(reason: reason, isEnabled: false, store: store)

        await sut.save("123456", cardId: "AB01000000045060", batchId: "AC17") { store.recordRequest() }

        #expect(store.requests == 0)
        #expect(store.requestsAtSave.isEmpty)
    }

    private func makeSUT(reason: AccessCodeSystemPasswordSaver.Reason, isEnabled: Bool, store: StoreSpy) -> AccessCodeSystemPasswordSaver {
        var config = Config()
        config.passwordManagerDomain = "tangem.com"
        config.usesPasswordManager = isEnabled
        config.showsResetCodesIntro = isEnabled

        return AccessCodeSystemPasswordSaver(config: config, reason: reason, passwordManagerFactory: store)
    }
}

// MARK: - Helpers

private extension AccessCodeSystemPasswordSaverTests {
    func userName(productType: ProductType, batchId: String?) -> String {
        var config = Config()
        config.productType = productType
        let device = AccessCodeSystemPasswordSaver(config: config, reason: .creation).makeDevice(cardId: cardId, batchId: batchId)

        return AccessCodeSystemPasswordCredential(device: device, accessCode: "access code").user
    }
}

// MARK: - Stubs

private final class StoreSpy: SystemPasswordSavingFactory, SystemPasswordSaving {
    private let state = OSAllocatedUnfairLock(initialState: State())

    var requests: Int {
        state.withLock { $0.requests }
    }

    var requestsAtSave: [Int] {
        state.withLock { $0.requestsAtSave }
    }

    func recordRequest() {
        state.withLock { $0.requests += 1 }
    }

    func make(domain: String) -> any SystemPasswordSaving {
        self
    }

    func save(_ credential: some SystemPasswordCredential) async throws {
        state.withLock { $0.requestsAtSave.append($0.requests) }
    }

    struct State {
        var requests = 0
        var requestsAtSave: [Int] = []
    }
}
