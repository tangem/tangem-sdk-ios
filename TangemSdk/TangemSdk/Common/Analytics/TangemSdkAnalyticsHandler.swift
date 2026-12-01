//
//  TangemSdkAnalyticsHandler.swift
//  TangemSdk
//
//  Created by [REDACTED_AUTHOR]
//  Copyright © 2026 Tangem AG. All rights reserved.
//

import Foundation

@MainActor
public protocol TangemSdkAnalyticsHandler: AnyObject, Sendable {
    func log(_ event: TangemSdkAnalyticsEvent)
}
