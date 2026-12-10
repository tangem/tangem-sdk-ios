//
//  UserCodeInputMethodDetector.swift
//  TangemSdk
//
//  Created by [REDACTED_AUTHOR]
//  Copyright © 2026 Tangem AG. All rights reserved.
//

import Foundation

enum UserCodeInputMethodDetector {
    static func inputMethod(from oldText: String, to newText: String) -> TangemSdkIdentifier.InputMethod {
        insertedCount(from: oldText, to: newText) > 1 ? .autofill : .typed
    }

    private static func insertedCount(from oldText: String, to newText: String) -> Int {
        let prefixCount = zip(oldText, newText).prefix { old, new in old == new }.count
        let oldRest = oldText.dropFirst(prefixCount)
        let newRest = newText.dropFirst(prefixCount)
        let suffixCount = zip(oldRest.reversed(), newRest.reversed()).prefix { old, new in old == new }.count

        return newRest.count - suffixCount
    }
}
