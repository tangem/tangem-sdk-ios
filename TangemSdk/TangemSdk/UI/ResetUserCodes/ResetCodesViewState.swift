//
//  ResetCodesViewState.swift
//  TangemSdk
//
//  Created by [REDACTED_AUTHOR]
//  Copyright © 2021 Tangem AG. All rights reserved.
//

import Foundation

public enum ResetCodesViewState {
    case empty
    case requestCode(UserCodeRequest)
    case resetCodes(ResetCodesRequest)
}

extension ResetCodesViewState {
    var userCodeFlow: UserCodeFlow? {
        switch self {
        case .empty: return nil
        case .requestCode(let request): return request.userCodeFlow
        case .resetCodes(let request): return request.userCodeFlow
        }
    }
}
