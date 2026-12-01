//
//  View+UserCodeScreen.swift
//  TangemSdk
//
//  Created by [REDACTED_AUTHOR]
//  Copyright © 2026 Tangem AG. All rights reserved.
//

import SwiftUI

extension View {
    func userCodeScreen(_ screen: TangemSdkScreen?, flow: UserCodeFlow?) -> some View {
        environment(\.userCodeFlow, flow)
            .environment(\.userCodeScreen, screen)
    }
}
