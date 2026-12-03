//
//  OnlineAttestationServiceFactory.swift
//  TangemSdk
//
//  Created by [REDACTED_AUTHOR]
//  Copyright © 2025 Tangem AG. All rights reserved.
//

import Foundation

public struct OnlineAttestationServiceFactory {
    private let networkService: NetworkServiceProtocol

    public init(networkService: NetworkServiceProtocol) {
        self.networkService = networkService
    }

    func makeService(for card: Card) -> OnlineAttestationService {
        return makeService(
            cardId: card.cardId,
            cardPublicKey: card.cardPublicKey,
            issuerPublicKey: card.issuer.publicKey,
            firmwareVersion: card.firmwareVersion
        )
    }

    func makeService(
        cardId: String,
        cardPublicKey: Data,
        issuerPublicKey: Data,
        firmwareVersion: FirmwareVersion
    ) -> OnlineAttestationService {
        if firmwareVersion.type == .sdk {
            return DevOnlineAttestationService(cardPublicKey: cardPublicKey)
        }

        let verifier = OnlineAttestationVerifier(
            cardPublicKey: cardPublicKey,
            issuerPublicKey: issuerPublicKey
        )

        return CommonOnlineAttestationService(
            cardId: cardId,
            cardPublicKey: cardPublicKey,
            verifier: verifier,
            networkService: networkService
        )
    }
}
