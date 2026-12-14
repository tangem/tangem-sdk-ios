//
//  AccessCodeSystemPasswordSaver.swift
//  TangemSdk
//
//  Created by [REDACTED_AUTHOR]
//  Copyright © 2026 Tangem AG. All rights reserved.
//

import Foundation

struct AccessCodeSystemPasswordSaver {
    let config: Config

    func save(_ accessCode: String, cardId: String, batchId: String?) async {
        guard config.usesPasswordManager, let domain = config.passwordManagerDomain else {
            return
        }

        let device = makeDevice(cardId: cardId, batchId: batchId)
        let credential = AccessCodeSystemPasswordCredential(device: device, accessCode: accessCode)

        do {
            try await SystemPasswordManagerService(domain: domain).save(credential)
        } catch {
            Log.error(error)
        }
    }

    func makeDevice(cardId: String, batchId: String?) -> AccessCodeSystemPasswordCredential.Device {
        let isRing = batchId.map(BatchId.isRing) ?? (config.productType == .ring)

        return AccessCodeSystemPasswordCredential.Device(
            cardId: cardId,
            kind: isRing ? .ring : .card
        )
    }
}
