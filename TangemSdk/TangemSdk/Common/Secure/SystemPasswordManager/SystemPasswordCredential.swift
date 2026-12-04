//
//  SystemPasswordCredential.swift
//  TangemSdk
//
//  Created by [REDACTED_AUTHOR]
//  Copyright © 2026 Tangem AG. All rights reserved.
//

import Foundation

protocol SystemPasswordCredential: Sendable {
    var user: String { get }
    var password: String { get }
}
