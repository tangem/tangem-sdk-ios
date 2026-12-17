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
    case userCodeSubmitted(inputMethod: TangemSdkIdentifier.InputMethod)
    case userCodeRejected(attempt: Int)
    case userCodeAccepted(attempt: Int, inputMethod: TangemSdkIdentifier.InputMethod)
    case resetCodesFinished
    case resetCodesAccessCodeSaveRequested
    case resetCodesUnavailable(reason: TangemSdkIdentifier.ResetUnavailableReason)
    case resetCodesScanFailed(errorCode: Int, screen: TangemSdkIdentifier.Screen)
    case resetCodesScanTimedOut(screen: TangemSdkIdentifier.Screen)
    case resetCodesScanCancelled(screen: TangemSdkIdentifier.Screen)
}

extension TangemSdkAnalyticsEvent {
    static func resetCodesScanOutcome(of error: TangemSdkError, on screen: TangemSdkIdentifier.Screen) -> TangemSdkAnalyticsEvent {
        switch error {
        case .userCancelled:
            return .resetCodesScanCancelled(screen: screen)
        case .nfcTimeout, .readerSessionInvalidationErrorSessionTimeout:
            return .resetCodesScanTimedOut(screen: screen)
        default:
            return .resetCodesScanFailed(errorCode: error.code, screen: screen)
        }
    }
}
