//
//  UserCodeToolbar.swift
//  TangemSdk
//
//  Created by [REDACTED_AUTHOR]
//  Copyright © 2026 Tangem AG. All rights reserved.
//

import SwiftUI

extension View {
    func userCodeToolbar(onClose: @escaping () -> Void) -> some View {
        modifier(UserCodeToolbar(onClose: onClose))
    }
}

private struct UserCodeToolbar: ViewModifier {
    let onClose: () -> Void

    @EnvironmentObject private var style: TangemSdkStyle
    @Environment(\.userCodeFlow) private var userCodeFlow
    @Environment(\.userCodeScreen) private var userCodeScreen

    private var supportScreen: TangemSdkIdentifier.Screen? {
        guard let userCodeFlow, userCodeFlow.isSupportAvailable else { return nil }

        return userCodeScreen
    }

    func body(content: Content) -> some View {
        if userCodeFlow?.usesNewFlow == true {
            NavigationStack {
                content
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar { toolbarItems }
            }
        } else {
            content
        }
    }

    @ToolbarContentBuilder
    private var toolbarItems: some ToolbarContent {
        if #available(iOS 26.0, *) {
            if let supportScreen {
                ToolbarItem(placement: .topBarTrailing) {
                    supportButton(screen: supportScreen)
                }

                ToolbarSpacer(.fixed, placement: .topBarTrailing)
            }

            ToolbarItem(placement: .topBarTrailing) {
                Button(role: .close, action: onClose)
            }
        } else {
            if let supportScreen {
                ToolbarItem(placement: .topBarTrailing) {
                    supportButton(screen: supportScreen)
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
