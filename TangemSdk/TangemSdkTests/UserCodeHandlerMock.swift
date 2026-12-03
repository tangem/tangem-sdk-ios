//
//  UserCodeHandlerMock.swift
//  TangemSdkTests
//
//  Created by [REDACTED_AUTHOR]
//  Copyright © 2026 Tangem AG. All rights reserved.
//

import Foundation
@testable import TangemSdk

@MainActor
final class UserCodeHandlerMock: TangemSdkSupportHandler, TangemSdkAnalyticsHandler {
    private(set) var events: [TangemSdkAnalyticsEvent] = []
    private(set) var supportScreens: [TangemSdkIdentifier.Screen] = []

    func openSupport(from screen: TangemSdkIdentifier.Screen) {
        supportScreens.append(screen)
    }

    func log(_ event: TangemSdkAnalyticsEvent) {
        events.append(event)
    }
}
