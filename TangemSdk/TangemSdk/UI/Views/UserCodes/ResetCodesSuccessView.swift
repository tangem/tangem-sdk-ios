//
//  ResetCodesSuccessView.swift
//  TangemSdk
//
//  Created by [REDACTED_AUTHOR]
//  Copyright © 2026 Tangem AG. All rights reserved.
//

import SwiftUI

struct ResetCodesSuccessView: View {
    let cardId: String?
    let onFinish: () -> Void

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
    }

    private func finish() {
        guard !isFinished else { return }

        isFinished = true
        onFinish()
    }

    private var message: String {
        guard let cardId, !cardId.isEmpty else {
            return "reset_codes_success_body".localized
        }

        return "reset_codes_success_body_format".localized(cardId)
    }
}

// MARK: - Previews

#Preview {
    ResetCodesSuccessView(cardId: "••0000", onFinish: {})
        .environmentObject(TangemSdkStyle().withUserCodeDesign())
}
