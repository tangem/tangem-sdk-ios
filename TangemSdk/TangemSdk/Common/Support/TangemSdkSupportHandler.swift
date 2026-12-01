//
//  TangemSdkSupportHandler.swift
//  TangemSdk
//
//  Created by [REDACTED_AUTHOR]
//  Copyright © 2026 Tangem AG. All rights reserved.
//

import Foundation

@MainActor
public protocol TangemSdkSupportHandler: AnyObject, Sendable {
    func openSupport(from screen: TangemSdkIdentifier.Screen)
}
