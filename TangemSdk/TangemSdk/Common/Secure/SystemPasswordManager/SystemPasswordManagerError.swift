//
//  SystemPasswordManagerError.swift
//  TangemSdk
//
//  Created by [REDACTED_AUTHOR]
//  Copyright © 2026 Tangem AG. All rights reserved.
//

import Foundation

enum SystemPasswordManagerError: Error {
    case anchorNotFound
    case saveFailed(domain: String, code: Int)
}
