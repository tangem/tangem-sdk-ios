//
//  UserCodeToolbarItems.swift
//  TangemSdk
//
//  Created by [REDACTED_AUTHOR]
//  Copyright © 2026 Tangem AG. All rights reserved.
//

import SwiftUI

struct UserCodeToolbarItems: ToolbarContent {
    let supportScreen: TangemSdkIdentifier.Screen?
    let onClose: () -> Void

    @EnvironmentObject private var style: TangemSdkStyle
    @Environment(\.userCodeFlow) private var userCodeFlow

    private var availableSupportScreen: TangemSdkIdentifier.Screen? {
        guard let userCodeFlow, userCodeFlow.isSupportAvailable else { return nil }

        return supportScreen
    }

    var body: some ToolbarContent {
        if #available(iOS 26.0, *) {
            if let availableSupportScreen {
                ToolbarItem(placement: .topBarTrailing) {
                    supportButton(screen: availableSupportScreen)
                }

                ToolbarSpacer(.fixed, placement: .topBarTrailing)
            }

            ToolbarItem(placement: .topBarTrailing) {
                Button(role: .close, action: onClose)
            }
        } else {
            if let availableSupportScreen {
                ToolbarItem(placement: .topBarTrailing) {
                    supportButton(screen: availableSupportScreen)
                        .tint(style.colors.tint)
                }
            }

            ToolbarItem(placement: .topBarTrailing) {
                Button(action: onClose) {
                    Image(systemName: "xmark")
                }
                .tint(style.colors.tint)
            }
        }
    }

    private func supportButton(screen: TangemSdkIdentifier.Screen) -> some View {
        Button("common_support".localized) {
            userCodeFlow?.openSupport(from: screen)
        }
    }
}
