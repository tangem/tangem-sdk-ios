//
//  ExampleSupportHandler.swift
//  TangemSdkExample
//
//  Created by [REDACTED_AUTHOR]
//  Copyright © 2026 Tangem AG. All rights reserved.
//

import Foundation
import TangemSdk

@MainActor
final class ExampleSupportHandler: TangemSdkSupportHandler {
    var onMessage: ((String) -> Void)?

    func openSupport(from screen: TangemSdkScreen) {
        report("Support opened from \(screen)")
    }

    private func report(_ message: String) {
        print(message)
        onMessage?(message)
    }
}
