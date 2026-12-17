//
//  UserCodeAnalytics.swift
//  TangemSdk
//
//  Created by [REDACTED_AUTHOR]
//  Copyright © 2026 Tangem AG. All rights reserved.
//

import Foundation

@MainActor
final class UserCodeAnalytics {
    private let handler: TangemSdkAnalyticsHandler?

    private var accessCodeAttempts = AccessCodeAttemptTracker()

    nonisolated init(handler: TangemSdkAnalyticsHandler?) {
        self.handler = handler
    }

    nonisolated func log(_ event: TangemSdkAnalyticsEvent) {
        performOnMain { analytics in analytics.deliver(event) }
    }

    nonisolated func logScanFailure(_ error: TangemSdkError, on screen: TangemSdkIdentifier.Screen) {
        log(.resetCodesScanOutcome(of: error, on: screen))
    }

    nonisolated func logRejectedCode(of type: UserCodeType) {
        performOnMain { analytics in analytics.deliverRejectedCode(of: type) }
    }

    nonisolated func logAcceptedAccessCode() {
        performOnMain { analytics in analytics.deliverAcceptedAccessCode() }
    }

    nonisolated func discardSubmittedCode() {
        performOnMain { analytics in analytics.accessCodeAttempts.discardSubmittedCode() }
    }

    func deliver(_ event: TangemSdkAnalyticsEvent) {
        handler?.log(event)
    }

    func deliverScreenOpened(_ screen: TangemSdkIdentifier.Screen, codeType: UserCodeType?) {
        if screen == .enterUserCode, accessCodeAttempts.hasRejectedAttempts {
            return
        }

        if screen == .changeUserCodeNewCode, codeType == .passcode {
            return
        }

        deliver(.screenOpened(screen))
    }

    func deliverEnterCodeResult(
        _ result: Result<String, TangemSdkError>,
        type: UserCodeType,
        inputMethod: TangemSdkIdentifier.InputMethod
    ) {
        switch (result, type) {
        case (.success, .accessCode):
            accessCodeAttempts.submit(inputMethod: inputMethod)
            deliver(.userCodeSubmitted(inputMethod: inputMethod))
        case (.success, .passcode):
            deliverTap(for: result, on: .enterUserCode)
        case (.failure, _):
            accessCodeAttempts.reset()
            deliverTap(for: result, on: .enterUserCode)
        }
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

    private func deliverRejectedCode(of type: UserCodeType) {
        guard type == .accessCode, let attempt = accessCodeAttempts.reject() else { return }

        deliver(.userCodeRejected(attempt: attempt))
    }

    private func deliverAcceptedAccessCode() {
        guard let attempt = accessCodeAttempts.accept() else { return }

        deliver(.userCodeAccepted(attempt: attempt.number, inputMethod: attempt.inputMethod))
    }

    private nonisolated func performOnMain(_ action: @escaping @MainActor (UserCodeAnalytics) -> Void) {
        runOnMainThread {
            MainActor.assumeIsolated { action(self) }
        }
    }
}
