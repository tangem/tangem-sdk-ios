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
    let keepsAccessCodeEdgeSpaces: Bool
    let analytics: UserCodeAnalytics

    var isSupportAvailable: Bool { supportHandler != nil }

    var edgeSpacesTracker: UserCodeEdgeSpacesTracker

    private let supportHandler: TangemSdkSupportHandler?

    nonisolated init(
        usesNewFlow: Bool,
        showsResetCodesIntro: Bool,
        usesNewEnterCodeScreen: Bool = false,
        alwaysShowsForgotCode: Bool = false,
        usesPasswordManager: Bool = true,
        keepsAccessCodeEdgeSpaces: Bool = false,
        supportHandler: TangemSdkSupportHandler?,
        analyticsHandler: TangemSdkAnalyticsHandler?
    ) {
        self.usesNewFlow = usesNewFlow
        self.showsResetCodesIntro = showsResetCodesIntro && usesNewFlow
        self.usesNewEnterCodeScreen = usesNewEnterCodeScreen
        forgotCodePolicy = ForgotCodePolicy(
            usesNewEnterCodeScreen: usesNewEnterCodeScreen,
            alwaysShowsForgotCode: alwaysShowsForgotCode
        )
        self.usesPasswordManager = usesPasswordManager
        self.keepsAccessCodeEdgeSpaces = keepsAccessCodeEdgeSpaces
        self.supportHandler = supportHandler
        analytics = UserCodeAnalytics(handler: analyticsHandler)
        edgeSpacesTracker = UserCodeEdgeSpacesTracker(keepsAccessCodeEdgeSpaces: keepsAccessCodeEdgeSpaces)
    }

    func usesNewDesign(on screen: TangemSdkIdentifier.Screen?) -> Bool {
        usesNewFlow || (usesNewEnterCodeScreen && screen == .enterUserCode)
    }

    func openSupport(from screen: TangemSdkIdentifier.Screen) {
        analytics.deliver(.buttonTapped(.support, screen: screen))
        supportHandler?.openSupport(from: screen)
    }
}
