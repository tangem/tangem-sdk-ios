//
//  AccessCodeSystemPasswordCredentialTests.swift
//  TangemSdkTests
//
//  Created by [REDACTED_AUTHOR]
//  Copyright © 2026 Tangem AG. All rights reserved.
//

import Foundation
import Testing
@testable import TangemSdk

@Suite("Access code credential for the system password manager")
struct AccessCodeSystemPasswordCredentialTests {
    typealias Device = AccessCodeSystemPasswordCredential.Device

    private static let kinds: [Device.Kind] = [.card, .ring]

    private let cardId = "CB79000000018201"

    @Test(
        "The user name is the mask of the device kind followed by the last visible characters of the card ID",
        arguments: [
            (Device.Kind.card, "Tangem ••8201"),
            (Device.Kind.ring, "Tangem Ring ••8201"),
        ]
    )
    func userName(kind: Device.Kind, expected: String) {
        let credential = makeSUT(device: Device(cardId: cardId, kind: kind))

        #expect(credential.user == expected)
    }

    @Test("A card and a ring with the same card ID get different user names")
    func userNameDiffersByKind() {
        let card = makeSUT(device: Device(cardId: cardId, kind: .card))
        let ring = makeSUT(device: Device(cardId: cardId, kind: .ring))

        #expect(card.user != ring.user)
    }

    @Test("Devices of one kind whose card IDs end differently get different user names", arguments: kinds)
    func userNameDiffersByCardIdEnding(kind: Device.Kind) {
        let first = makeSUT(device: Device(cardId: cardId, kind: kind))
        let second = makeSUT(device: Device(cardId: "CB79000000018219", kind: kind))

        #expect(first.user != second.user)
    }

    @Test("The password is the access code exactly as it was passed in", arguments: kinds)
    func password(kind: Device.Kind) {
        let accessCode = "Access Code 1"
        let credential = makeSUT(device: Device(cardId: cardId, kind: kind), accessCode: accessCode)

        #expect(credential.password == accessCode)
    }
}

// MARK: - Helpers

private extension AccessCodeSystemPasswordCredentialTests {
    func makeSUT(device: Device, accessCode: String = "access code") -> AccessCodeSystemPasswordCredential {
        AccessCodeSystemPasswordCredential(device: device, accessCode: accessCode)
    }
}
