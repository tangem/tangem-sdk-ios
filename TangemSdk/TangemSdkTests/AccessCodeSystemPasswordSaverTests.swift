//
//  AccessCodeSystemPasswordSaverTests.swift
//  TangemSdkTests
//
//  Created by [REDACTED_AUTHOR]
//  Copyright © 2026 Tangem AG. All rights reserved.
//

import Foundation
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

// MARK: - Helpers

private extension AccessCodeSystemPasswordSaverTests {
    func userName(productType: ProductType, batchId: String?) -> String {
        var config = Config()
        config.productType = productType
        let device = AccessCodeSystemPasswordSaver(config: config).makeDevice(cardId: cardId, batchId: batchId)

        return AccessCodeSystemPasswordCredential(device: device, accessCode: "access code").user
    }
}
