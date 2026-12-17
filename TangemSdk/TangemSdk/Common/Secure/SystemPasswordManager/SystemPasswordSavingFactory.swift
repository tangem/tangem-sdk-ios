//
//  SystemPasswordSavingFactory.swift
//  TangemSdk
//
//  Created by [REDACTED_AUTHOR]
//  Copyright © 2026 Tangem AG. All rights reserved.
//

import Foundation

protocol SystemPasswordSavingFactory: Sendable {
    func make(domain: String) -> any SystemPasswordSaving
}

struct SystemPasswordManagerServiceFactory: SystemPasswordSavingFactory {
    func make(domain: String) -> any SystemPasswordSaving {
        SystemPasswordManagerService(domain: domain)
    }
}
