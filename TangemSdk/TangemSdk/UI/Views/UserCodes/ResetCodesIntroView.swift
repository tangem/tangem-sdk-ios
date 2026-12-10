//
//  ResetCodesIntroView.swift
//  TangemSdk
//
//  Created by [REDACTED_AUTHOR]
//  Copyright © 2026 Tangem AG. All rights reserved.
//

import SwiftUI

struct ResetCodesIntroView: View {
    let completion: CompletionResult<Void>

    @EnvironmentObject var style: TangemSdkStyle

    var body: some View {
        VStack(spacing: 0) {
            FillingScrollView { _ in
                VStack(spacing: 40) {
                    VStack(spacing: 12) {
                        Image(decorative: "reset_codes_intro", bundle: .sdkBundle)
                            .renderingMode(.template)
                            .frame(width: 80, height: 80)

                        UserCodeHeadline(
                            title: "reset_codes_btn_forgot_your_code".localized,
                            message: "reset_codes_intro_subtitle".localized
                        )
                    }

                    VStack(alignment: .leading, spacing: 28) {
                        point(
                            icon: "reset_codes_intro_wallet",
                            title: "reset_codes_intro_backup_title".localized,
                            message: "reset_codes_intro_backup_body".localized
                        )

                        point(
                            icon: "reset_codes_intro_coinToken",
                            title: "reset_codes_intro_assets_title".localized,
                            message: "reset_codes_intro_assets_body".localized
                        )
                    }
                    .padding(.horizontal, 24)
                }
                .padding(.top, 24)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            }

            SdkButton(
                title: "common_continue".localized,
                colors: style.colors.buttonColors,
                action: { completion(.success(())) }
            )
        }
        .padding([.horizontal, .bottom])
    }

    private func point(icon: String, title: String, message: String) -> some View {
        HStack(spacing: 16) {
            Image(decorative: icon, bundle: .sdkBundle)
                .renderingMode(.template)
                .frame(width: 24, height: 24)
                .frame(width: 42, height: 42)
                .background(Circle().fill(Color(UIColor.UserCodeDesign.bgTransparentSecondary)))

            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.system(size: 16, weight: .medium))

                Text(message)
                    .font(.system(size: 15))
                    .foregroundColor(style.colors.secondaryText)
            }
            .fixedSize(horizontal: false, vertical: true)
        }
    }
}

// MARK: - Previews

#Preview {
    ResetCodesIntroView(completion: { _ in })
        .environmentObject(TangemSdkStyle().withUserCodeDesign())
}
