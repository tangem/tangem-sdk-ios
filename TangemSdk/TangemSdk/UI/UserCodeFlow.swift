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
    let usesPasswordManager: Bool

    var isSupportAvailable: Bool { supportHandler != nil }

    private let supportHandler: TangemSdkSupportHandler?
    private let analyticsHandler: TangemSdkAnalyticsHandler?

    nonisolated init(
        usesNewFlow: Bool,
        showsResetCodesIntro: Bool,
        usesNewEnterCodeScreen: Bool = false,
        usesPasswordManager: Bool = true,
        supportHandler: TangemSdkSupportHandler?,
        analyticsHandler: TangemSdkAnalyticsHandler?
    ) {
        self.usesNewFlow = usesNewFlow
        self.showsResetCodesIntro = showsResetCodesIntro && usesNewFlow
        self.usesNewEnterCodeScreen = usesNewEnterCodeScreen
        self.usesPasswordManager = usesPasswordManager
        self.supportHandler = supportHandler
        self.analyticsHandler = analyticsHandler
    }

    func usesNewDesign(on screen: TangemSdkIdentifier.Screen?) -> Bool {
        usesNewFlow || (usesNewEnterCodeScreen && screen == .enterUserCode)
    }

    nonisolated func log(_ event: TangemSdkAnalyticsEvent) {
        if Thread.isMainThread {
            MainActor.assumeIsolated { deliver(event) }
        } else {
            Task { @MainActor in self.deliver(event) }
        }
    }

    nonisolated func logFailure(_ error: TangemSdkError) {
        guard !error.isUserCancelled else { return }

        log(.resetCodesFailed(errorCode: error.code))
    }

    func openSupport(from screen: TangemSdkIdentifier.Screen) {
        deliver(.buttonTapped(.support, screen: screen))
        supportHandler?.openSupport(from: screen)
    }

    func deliver(_ event: TangemSdkAnalyticsEvent) {
        analyticsHandler?.log(event)
    }

    func deliverTap<Value>(for result: Result<Value, TangemSdkError>, on screen: TangemSdkIdentifier.Screen) {
        let button: TangemSdkIdentifier.Button?

        switch result {
        case .success:
            button = .continue
        case .failure(.userForgotTheCode):
            button = .forgotCode
        case .failure(.userCancelled):
            button = .close
        case .failure:
            button = nil
        }

        if let button {
            deliver(.buttonTapped(button, screen: screen))
        }
    }
}
