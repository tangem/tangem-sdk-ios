//
//  AccessCodeAttemptTracker.swift
//  TangemSdk
//
//  Created by [REDACTED_AUTHOR]
//  Copyright © 2026 Tangem AG. All rights reserved.
//

import Foundation

struct AccessCodeAttemptTracker {
    struct AcceptedAttempt {
        let number: Int
        let inputMethod: TangemSdkIdentifier.InputMethod
    }

    var hasRejectedAttempts: Bool { rejectedAttempts > 0 }

    private var submittedInputMethod: TangemSdkIdentifier.InputMethod?
    private var rejectedAttempts = 0

    mutating func submit(inputMethod: TangemSdkIdentifier.InputMethod) {
        submittedInputMethod = inputMethod
    }

    mutating func reject() -> Int? {
        guard submittedInputMethod != nil else { return nil }

        submittedInputMethod = nil
        rejectedAttempts += 1
        return rejectedAttempts
    }

    mutating func accept() -> AcceptedAttempt? {
        guard let submittedInputMethod else { return nil }

        let attempt = AcceptedAttempt(number: rejectedAttempts + 1, inputMethod: submittedInputMethod)
        reset()
        return attempt
    }

    mutating func discardSubmittedCode() {
        submittedInputMethod = nil
    }

    mutating func reset() {
        submittedInputMethod = nil
        rejectedAttempts = 0
    }
}
