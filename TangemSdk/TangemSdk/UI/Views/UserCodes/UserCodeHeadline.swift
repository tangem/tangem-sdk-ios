//
//  UserCodeHeadline.swift
//  TangemSdk
//
//  Created by [REDACTED_AUTHOR]
//  Copyright © 2026 Tangem AG. All rights reserved.
//

import SwiftUI

struct UserCodeHeadline: View {
    let title: String
    let message: String

    @EnvironmentObject var style: TangemSdkStyle

    var body: some View {
        VStack(spacing: 12) {
            Text(title)
                .font(.system(size: 28, weight: .bold))

            if !message.isEmpty {
                Text(message)
                    .font(.system(size: 16))
                    .foregroundColor(style.colors.secondaryText)
            }
        }
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
    }
}
