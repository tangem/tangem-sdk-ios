//
//  View+UserCodeScreen.swift
//  TangemSdk
//
//  Created by [REDACTED_AUTHOR]
//  Copyright © 2026 Tangem AG. All rights reserved.
//

import SwiftUI

extension View {
    func userCodeScreen(_ screen: TangemSdkIdentifier.Screen?, flow: UserCodeFlow?, codeType: UserCodeType? = nil) -> some View {
        environment(\.userCodeFlow, flow)
            .environment(\.userCodeScreen, screen)
            .task(id: screen) {
                if let screen {
                    flow?.analytics.deliverScreenOpened(screen, codeType: codeType)
                }
            }
    }
}
