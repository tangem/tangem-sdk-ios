//
//  ResetCodesSuccessRequest.swift
//  TangemSdk
//
//  Created by [REDACTED_AUTHOR]
//  Copyright © 2026 Tangem AG. All rights reserved.
//

import Foundation

public final class ResetCodesSuccessRequest {
    public let cardId: String?

    let userCodeFlow: UserCodeFlow

    private var completion: (() -> Void)?

    init(cardId: String?, userCodeFlow: UserCodeFlow, completion: @escaping () -> Void) {
        self.cardId = cardId
        self.userCodeFlow = userCodeFlow
        self.completion = completion
    }

    public func finish() {
        let completion = completion
        self.completion = nil
        completion?()
    }
}
