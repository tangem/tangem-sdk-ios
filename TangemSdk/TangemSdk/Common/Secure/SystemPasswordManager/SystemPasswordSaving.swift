//
//  SystemPasswordSaving.swift
//  TangemSdk
//
//  Created by [REDACTED_AUTHOR]
//  Copyright © 2026 Tangem AG. All rights reserved.
//

import Foundation

protocol SystemPasswordSaving: Sendable {
    func save(_ credential: some SystemPasswordCredential) async throws
}
