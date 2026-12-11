//
//  UserCodeResetUnavailabilityReason.swift
//  TangemSdk
//
//  Created by [REDACTED_AUTHOR]
//  Copyright © 2026 Tangem AG. All rights reserved.
//

import Foundation

enum UserCodeResetUnavailabilityReason: Equatable {
    case noBackup
    case recoveryDisabled

    init?(card: Card) {
        guard card.canResetPin else {
            self = .noBackup
            return
        }

        guard card.userSettings.isUserCodeRecoveryAllowed else {
            self = .recoveryDisabled
            return
        }

        return nil
    }

    init?(error: TangemSdkError) {
        switch error {
        case .noActiveBackup, .notSupportedFirmwareVersion:
            self = .noBackup
        case .userCodeRecoveryDisabled:
            self = .recoveryDisabled
        default:
            return nil
        }
    }

    var analyticsReason: TangemSdkIdentifier.ResetUnavailableReason {
        switch self {
        case .noBackup: .noBackup
        case .recoveryDisabled: .recoveryDisabled
        }
    }

    var title: String {
        "reset_codes_unavailable_title".localized
    }

    var message: String {
        "reset_codes_unavailable_message".localized
    }

    var buttonTitle: String {
        "common_got_it".localized
    }
}
