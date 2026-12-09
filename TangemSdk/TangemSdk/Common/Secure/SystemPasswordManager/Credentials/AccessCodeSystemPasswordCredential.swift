//
//  AccessCodeSystemPasswordCredential.swift
//  TangemSdk
//
//  Created by [REDACTED_AUTHOR]
//  Copyright © 2026 Tangem AG. All rights reserved.
//

import Foundation

struct AccessCodeSystemPasswordCredential: SystemPasswordCredential {
    let user: String
    let password: String

    init(device: Device, accessCode: String) {
        user = device.makeUser()
        password = accessCode
    }
}

// MARK: - Device

extension AccessCodeSystemPasswordCredential {
    struct Device: Sendable {
        private let cardId: String
        private let kind: Kind

        init(cardId: String, kind: Kind) {
            self.cardId = cardId
            self.kind = kind
        }

        fileprivate func makeUser() -> String {
            let maskedCardId = CardIdFormatter(style: .masked).string(from: cardId) ?? cardId

            return "\(kind.productName) \(maskedCardId)"
        }
    }
}

extension AccessCodeSystemPasswordCredential.Device {
    enum Kind: Sendable {
        case card
        case ring

        fileprivate var productName: String {
            switch self {
            case .card: return "Tangem"
            case .ring: return "Tangem Ring"
            }
        }
    }
}
