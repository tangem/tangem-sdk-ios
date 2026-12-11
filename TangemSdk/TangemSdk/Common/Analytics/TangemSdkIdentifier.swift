//
//  TangemSdkIdentifier.swift
//  TangemSdk
//
//  Created by [REDACTED_AUTHOR]
//  Copyright © 2026 Tangem AG. All rights reserved.
//

import Foundation

public enum TangemSdkIdentifier {
    public enum Screen: Equatable, Sendable {
        case enterUserCode
        case resetCodesIntro
        case resetCodesNewCode
        case resetCodesScanResetCard
        case resetCodesScanConfirmationCard
        case resetCodesWriteResetCard
        case resetCodesSuccess
        case changeUserCodeNewCode
        case changeUserCodeSuccess
        case alreadyActivated
    }

    public enum Button: Equatable, Sendable {
        case `continue`
        case forgotCode
        case support
        case close
        case finish
        case newWallet
    }

    public enum InputMethod: Equatable, Sendable {
        case typed
        case autofill
    }

    public enum ResetUnavailableReason: Equatable, Sendable {
        case noBackup
        case recoveryDisabled
    }
}
