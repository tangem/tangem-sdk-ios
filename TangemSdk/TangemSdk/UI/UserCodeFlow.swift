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
    let showsResetCodesIntro: Bool
    let usesNewEnterCodeScreen: Bool
    let forgotCodePolicy: ForgotCodePolicy
    let usesPasswordManager: Bool
    let analytics: UserCodeAnalytics

    var isSupportAvailable: Bool { supportHandler != nil }

    private let supportHandler: TangemSdkSupportHandler?

    nonisolated init(
        usesNewFlow: Bool,
        showsResetCodesIntro: Bool,
        usesNewEnterCodeScreen: Bool = false,
        alwaysShowsForgotCode: Bool = false,
        usesPasswordManager: Bool = true,
        supportHandler: TangemSdkSupportHandler?,
        analyticsHandler: TangemSdkAnalyticsHandler?
    ) {
        self.usesNewFlow = usesNewFlow
        self.showsResetCodesIntro = showsResetCodesIntro && usesNewFlow
        self.usesNewEnterCodeScreen = usesNewEnterCodeScreen
        self.forgotCodePolicy = ForgotCodePolicy(
            usesNewEnterCodeScreen: usesNewEnterCodeScreen,
            alwaysShowsForgotCode: alwaysShowsForgotCode
        )
        self.usesPasswordManager = usesPasswordManager
        self.supportHandler = supportHandler
        analytics = UserCodeAnalytics(handler: analyticsHandler)
    }

    func usesNewDesign(on screen: TangemSdkIdentifier.Screen?) -> Bool {
        usesNewFlow || (usesNewEnterCodeScreen && screen == .enterUserCode)
    }

    func openSupport(from screen: TangemSdkIdentifier.Screen) {
        analytics.deliver(.buttonTapped(.support, screen: screen))
        supportHandler?.openSupport(from: screen)
    }
}
