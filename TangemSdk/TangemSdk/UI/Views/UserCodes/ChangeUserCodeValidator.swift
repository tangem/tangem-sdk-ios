//
//  ChangeUserCodeValidator.swift
//  TangemSdk
//
//  Created by [REDACTED_AUTHOR]
//  Copyright © 2026 Tangem AG. All rights reserved.
//

import Foundation

struct ChangeUserCodeValidator {
    private let type: UserCodeType
    private let normalizer: UserCodeNormalizer

    init(type: UserCodeType, normalizer: UserCodeNormalizer) {
        self.type = type
        self.normalizer = normalizer
    }

    func validate(code: String, confirmation: String) -> Result {
        let normalizedCode = normalizer.normalize(code, type: type)

        guard !normalizedCode.isEmpty, !normalizer.normalize(confirmation, type: type).isEmpty else {
            return .empty
        }

        if code != confirmation {
            return .mismatch
        }

        if normalizedCode.count < UserCodeType.minLength {
            return .tooShort
        }

        return .valid(code: normalizedCode, hasEdgeSpaces: normalizer.hasEdgeWhitespace(code, type: type))
    }

    func submit(code: String, confirmation: String, warnedCode: String?) -> SubmitDecision {
        guard case .valid(let validCode, let hasEdgeSpaces) = validate(code: code, confirmation: confirmation) else {
            return .blocked
        }

        if hasEdgeSpaces, warnedCode != code {
            return .showEdgeSpacesWarning
        }

        return .proceed(code: validCode)
    }
}

// MARK: - Types

extension ChangeUserCodeValidator {
    enum Result: Equatable {
        case empty
        case mismatch
        case tooShort
        case valid(code: String, hasEdgeSpaces: Bool)
    }

    enum SubmitDecision: Equatable {
        case blocked
        case showEdgeSpacesWarning
        case proceed(code: String)
    }
}
