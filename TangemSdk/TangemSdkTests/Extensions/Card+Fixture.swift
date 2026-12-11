//
//  Card+Fixture.swift
//  TangemSdkTests
//
//  Created by [REDACTED_AUTHOR]
//  Copyright © 2026 Tangem AG. All rights reserved.
//

import Foundation
@testable import TangemSdk

extension Card {
    static func fixture() throws -> Card {
        let data = try Bundle.readFileAsData(name: "Card", in: .root)
        return try JSONDecoder.tangemSdkDecoder.decode(Card.self, from: data)
    }
}
