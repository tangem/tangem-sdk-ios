//
//  UserCodeNormalizer.swift
//  TangemSdk
//
//  Created by [REDACTED_AUTHOR]
//  Copyright © 2026 Tangem AG. All rights reserved.
//

import Foundation

struct UserCodeNormalizer {
    private let keepsAccessCodeEdgeSpaces: Bool

    init(keepsAccessCodeEdgeSpaces: Bool) {
        self.keepsAccessCodeEdgeSpaces = keepsAccessCodeEdgeSpaces
    }

    func normalize(_ code: String, type: UserCodeType) -> String {
        guard keepsEdgeSpaces(for: type) else {
            return code.trim()
        }

        return isBlank(code) ? "" : code
    }

    func isBlank(_ code: String) -> Bool {
        code.trim().isEmpty
    }

    func hasEdgeWhitespace(_ code: String, type: UserCodeType) -> Bool {
        guard keepsEdgeSpaces(for: type), !isBlank(code) else {
            return false
        }

        return code.trim().count != code.count
    }

    func keepsEdgeSpaces(for type: UserCodeType) -> Bool {
        keepsAccessCodeEdgeSpaces && type == .accessCode
    }
}
