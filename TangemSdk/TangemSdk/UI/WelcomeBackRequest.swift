//
//  WelcomeBackRequest.swift
//  TangemSdk
//
//  Created by [REDACTED_AUTHOR]
//  Copyright © 2026 Tangem AG. All rights reserved.
//

import Foundation

public final class WelcomeBackRequest {
    let userCodeFlow: UserCodeFlow

    private var completion: CompletionResult<Void>?

    init(userCodeFlow: UserCodeFlow, completion: @escaping CompletionResult<Void>) {
        self.userCodeFlow = userCodeFlow
        self.completion = completion
    }

    public func confirm() {
        handle(.success(()))
    }

    public func cancel() {
        handle(.failure(.userCancelled))
    }

    private func handle(_ result: Result<Void, TangemSdkError>) {
        let completion = completion
        self.completion = nil
        completion?(result)
    }
}
