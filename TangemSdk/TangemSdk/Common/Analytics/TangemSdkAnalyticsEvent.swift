//
//  TangemSdkAnalyticsEvent.swift
//  TangemSdk
//
//  Created by [REDACTED_AUTHOR]
//  Copyright © 2026 Tangem AG. All rights reserved.
//

import Foundation

public enum TangemSdkAnalyticsEvent: Equatable, Sendable {
    case screenOpened(TangemSdkIdentifier.Screen)
    case buttonTapped(TangemSdkIdentifier.Button, screen: TangemSdkIdentifier.Screen)
    case resetCodesFinished
    case resetCodesFailed(errorCode: Int)
}
