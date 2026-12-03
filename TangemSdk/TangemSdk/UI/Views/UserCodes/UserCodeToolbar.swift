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

    func userCodePage() -> some View {
        frame(maxWidth: .infinity, maxHeight: .infinity)
            .foregroundColor(Color(UIColor.UserCodeDesign.textPrimary))
            .background(Color(UIColor.UserCodeDesign.bgPrimary).ignoresSafeArea())
    }
}

private struct UserCodeToolbar: ViewModifier {
    let onClose: () -> Void

    @Environment(\.userCodeFlow) private var userCodeFlow
    @Environment(\.userCodeScreen) private var userCodeScreen
    @Environment(\.hostsUserCodeToolbar) private var hostsUserCodeToolbar
    @EnvironmentObject private var style: TangemSdkStyle

    private var usesNewEnterCodeScreen: Bool {
        userCodeFlow?.usesNewEnterCodeScreen == true && userCodeScreen == .enterUserCode
    }

    func body(content: Content) -> some View {
        if userCodeFlow?.usesNewFlow == true || usesNewEnterCodeScreen, !hostsUserCodeToolbar {
            NavigationStack {
                content
                    .userCodePage()
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        UserCodeToolbarItems(
                            supportScreen: userCodeScreen,
                            onClose: onClose
                        )
                    }
            }
            .environmentObject(style.withUserCodeDesign())
        } else {
            content
        }
    }
}
