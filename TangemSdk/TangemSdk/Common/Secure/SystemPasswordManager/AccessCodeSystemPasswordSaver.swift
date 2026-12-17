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
    let reason: Reason
    var passwordManagerFactory: any SystemPasswordSavingFactory = SystemPasswordManagerServiceFactory()

    var domain: String? {
        guard isReasonEnabled else {
            return nil
        }

        return config.passwordManagerDomain
    }

    private var isReasonEnabled: Bool {
        switch reason {
        case .creation:
            config.usesPasswordManager
        case .reset:
            config.showsResetCodesIntro
        }
    }

    func save(_ accessCode: String, cardId: String, batchId: String?, onSaveRequested: () async -> Void) async {
        guard let domain else {
            return
        }

        let device = makeDevice(cardId: cardId, batchId: batchId)
        let credential = AccessCodeSystemPasswordCredential(device: device, accessCode: accessCode)

        await onSaveRequested()

        do {
            try await passwordManagerFactory.make(domain: domain).save(credential)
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

extension AccessCodeSystemPasswordSaver {
    enum Reason {
        case creation
        case reset
    }
}
