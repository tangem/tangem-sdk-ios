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
    case intro(ResetCodesIntroRequest)
    case requestCode(UserCodeRequest)
    case resetCodes(ResetCodesRequest)
    case success(ResetCodesSuccessRequest)
}

extension ResetCodesViewState {
    var userCodeFlow: UserCodeFlow? {
        switch self {
        case .empty: return nil
        case .intro(let request): return request.userCodeFlow
        case .requestCode(let request): return request.userCodeFlow
        case .resetCodes(let request): return request.userCodeFlow
        case .success(let request): return request.userCodeFlow
        }
    }
}
