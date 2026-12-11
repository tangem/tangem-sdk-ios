//
//  ForgotCodePolicy.swift
//  TangemSdk
//
//  Created by [REDACTED_AUTHOR]
//  Copyright © 2026 Tangem AG. All rights reserved.
//

import Foundation

struct ForgotCodePolicy {
    private let usesNewEnterCodeScreen: Bool
    private let alwaysShowsForgotCode: Bool

    init(usesNewEnterCodeScreen: Bool, alwaysShowsForgotCode: Bool) {
        self.usesNewEnterCodeScreen = usesNewEnterCodeScreen
        self.alwaysShowsForgotCode = alwaysShowsForgotCode && usesNewEnterCodeScreen
    }

    func availability(for card: Card?, codeType: UserCodeType) -> ForgotCodeAvailability {
        let alwaysShowsForgotAccessCode = alwaysShowsForgotCode && codeType == .accessCode

        guard alwaysShowsForgotAccessCode || (card?.canResetPin ?? false) else {
            return .notOffered
        }

        guard
            usesNewEnterCodeScreen,
            codeType == .accessCode,
            let reason = card.flatMap(UserCodeResetUnavailabilityReason.init(card:))
        else {
            return .available
        }

        return .blocked(reason)
    }

    func resetUnavailabilityReason(
        for error: TangemSdkError,
        at state: ResetPinService.State,
        codeType: UserCodeType
    ) -> UserCodeResetUnavailabilityReason? {
        guard usesNewEnterCodeScreen, codeType == .accessCode, state == .needScanResetCard else {
            return nil
        }

        return UserCodeResetUnavailabilityReason(error: error)
    }
}

enum ForgotCodeAvailability: Equatable {
    case notOffered
    case available
    case blocked(UserCodeResetUnavailabilityReason)
}
