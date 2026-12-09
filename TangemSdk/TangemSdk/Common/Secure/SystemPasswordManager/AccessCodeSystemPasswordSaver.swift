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

    func save(_ accessCode: String, cardId: String) async {
        guard config.usesPasswordManager, let domain = config.passwordManagerDomain else {
            return
        }

        let device = AccessCodeSystemPasswordCredential.Device(
            cardId: cardId,
            kind: config.productType == .ring ? .ring : .card
        )
        let credential = AccessCodeSystemPasswordCredential(device: device, accessCode: accessCode)

        do {
            try await SystemPasswordManagerService(domain: domain).save(credential)
        } catch {
            Log.error(error)
        }
    }
}
