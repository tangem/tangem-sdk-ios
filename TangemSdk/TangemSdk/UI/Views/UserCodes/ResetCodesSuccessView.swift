//
//  ResetCodesSuccessView.swift
//  TangemSdk
//
//  Created by [REDACTED_AUTHOR]
//  Copyright © 2026 Tangem AG. All rights reserved.
//

import SwiftUI

struct ResetCodesSuccessView: View {
    let request: ResetCodesSuccessRequest
    let screen: TangemSdkIdentifier.Screen

    @EnvironmentObject var style: TangemSdkStyle

    @State private var isFinished = false

    var body: some View {
        VStack(spacing: 0) {
            FillingScrollView { _ in
                VStack(spacing: 20) {
                    Image(decorative: "reset_codes_success", bundle: .sdkBundle)
                        .frame(width: 76, height: 76)

                    UserCodeHeadline(title: "reset_codes_success_title".localized, message: message)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }

            SdkButton(
                title: "common_finish".localized,
                colors: style.colors.buttonColors,
                action: finish
            )
        }
        .padding([.horizontal, .bottom])
        .userCodeScreen(screen, flow: request.userCodeFlow)
    }

    private func finish() {
        guard !isFinished else { return }

        isFinished = true
        request.userCodeFlow.analytics.deliver(.buttonTapped(.finish, screen: screen))
        request.finish()
    }

    private var message: String {
        guard let cardId = request.cardId, !cardId.isEmpty else {
            return "reset_codes_success_body".localized
        }

        return "reset_codes_success_body_format".localized(cardId)
    }
}

// MARK: - Previews

#Preview {
    let userCodeFlow = UserCodeFlow(usesNewFlow: true, showsResetCodesIntro: false, supportHandler: nil, analyticsHandler: nil)

    ResetCodesSuccessView(
        request: ResetCodesSuccessRequest(cardId: "••0000", userCodeFlow: userCodeFlow) {},
        screen: .resetCodesSuccess
    )
    .environmentObject(TangemSdkStyle().withUserCodeDesign())
}
