//
//  UserCodeEdgeSpacesTracker.swift
//  TangemSdk
//
//  Created by [REDACTED_AUTHOR]
//  Copyright © 2026 Tangem AG. All rights reserved.
//

import Foundation

struct UserCodeEdgeSpacesTracker {
    private let normalizer: UserCodeNormalizer
    private var trackedCodeHasEdgeSpaces = false

    init(keepsAccessCodeEdgeSpaces: Bool) {
        normalizer = UserCodeNormalizer(keepsAccessCodeEdgeSpaces: keepsAccessCodeEdgeSpaces)
    }

    mutating func track(_ result: Result<String, TangemSdkError>, type: UserCodeType) {
        guard case .success(let code) = result else {
            trackedCodeHasEdgeSpaces = false
            return
        }

        trackedCodeHasEdgeSpaces = normalizer.hasEdgeWhitespace(code, type: type)
    }

    func hasEdgeSpaces(for type: UserCodeType) -> Bool {
        normalizer.keepsEdgeSpaces(for: type) && trackedCodeHasEdgeSpaces
    }
}
