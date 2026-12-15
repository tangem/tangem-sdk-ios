//
//  UserCodeEdgeSpacesHint.swift
//  TangemSdk
//
//  Created by [REDACTED_AUTHOR]
//  Copyright © 2026 Tangem AG. All rights reserved.
//

import SwiftUI

struct UserCodeEdgeSpacesHint: View {
    let text: String

    var body: some View {
        HStack(alignment: .top, spacing: 4) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 13))

            Text(text)
                .font(.system(size: 13))
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
        }
        .foregroundColor(Color(UIColor.UserCodeDesign.iconStatusWarning))
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - Previews

#Preview {
    UserCodeEdgeSpacesHint(text: "user_code_edge_spaces_warning".localized)
        .padding()
}
