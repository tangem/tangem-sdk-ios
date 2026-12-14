//
//  BatchIdTests.swift
//  TangemSdkTests
//
//  Created by [REDACTED_AUTHOR]
//  Copyright © 2026 Tangem AG. All rights reserved.
//

import Foundation
import Testing
@testable import TangemSdk

@Suite("Ring by the batch ID")
struct BatchIdTests {
    @Test("A batch that starts with BA is a ring", arguments: ["BA01", "BA00"])
    func ring(batchId: String) {
        #expect(BatchId.isRing(batchId))
    }

    @Test("Any other batch is a card", arguments: ["AC17", "AB01", "BB01"])
    func card(batchId: String) {
        #expect(!BatchId.isRing(batchId))
    }
}
