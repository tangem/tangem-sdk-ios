//
//  UserCodeFlow.swift
//  TangemSdk
//
//  Created by [REDACTED_AUTHOR]
//  Copyright © 2026 Tangem AG. All rights reserved.
//

import Foundation

@MainActor
final class UserCodeFlow {
    let usesNewFlow: Bool

    var isSupportAvailable: Bool { supportHandler != nil }

    private let supportHandler: TangemSdkSupportHandler?

    nonisolated init(usesNewFlow: Bool, supportHandler: TangemSdkSupportHandler?) {
        self.usesNewFlow = usesNewFlow
        self.supportHandler = supportHandler
    }

    func openSupport(from screen: TangemSdkScreen) {
        supportHandler?.openSupport(from: screen)
    }
}
