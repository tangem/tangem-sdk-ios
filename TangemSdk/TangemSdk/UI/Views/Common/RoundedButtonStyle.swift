//
//  RoundedButtonStyle.swift
//  TangemSdk
//
//  Created by [REDACTED_AUTHOR]
//  Copyright © 2021 Tangem AG. All rights reserved.
//

import Foundation
import SwiftUI

struct SdkButton<Trailing: View>: View {
    private let title: String
    private let colors: TangemSdkStyle.ButtonColors
    private let isDisabled: Bool
    private let isLoading: Bool
    private let action: () -> Void
    private let trailing: Trailing

    init(
        title: String,
        colors: TangemSdkStyle.ButtonColors,
        isDisabled: Bool = false,
        isLoading: Bool = false,
        action: @escaping () -> Void,
        @ViewBuilder trailing: () -> Trailing
    ) {
        self.title = title
        self.colors = colors
        self.isDisabled = isDisabled
        self.isLoading = isLoading
        self.action = action
        self.trailing = trailing()
    }

    private var foregroundColor: Color {
        isDisabled ? colors.disabledForegroundColor : colors.foregroundColor
    }

    private var backgroundColor: Color {
        isDisabled ? colors.disabledBackgroundColor : colors.backgroundColor
    }

    var body: some View {
        Button(action: action) {
            label
                .frame(maxWidth: .infinity, minHeight: 46, maxHeight: 46)
                .background(backgroundColor)
                .overlay(loadingOverlay)
                .clipShape(Capsule(style: .continuous))
                .animation(.easeInOut(duration: 0.2), value: isDisabled)
        }
        .disabled(isDisabled || isLoading)
        .buttonStyle(BorderlessButtonStyle())
    }

    private var label: some View {
        HStack(spacing: 6) {
            Text(title)
                .font(.callout.weight(.medium))
                .foregroundColor(foregroundColor)
                .lineLimit(1)

            trailing
        }
    }

    @ViewBuilder
    private var loadingOverlay: some View {
        if isLoading {
            ZStack {
                backgroundColor
                ActivityIndicatorView(color: foregroundColor)
            }
        } else {
            Color.clear
        }
    }
}

extension SdkButton where Trailing == EmptyView {
    init(
        title: String,
        colors: TangemSdkStyle.ButtonColors,
        isDisabled: Bool = false,
        isLoading: Bool = false,
        action: @escaping () -> Void
    ) {
        self.init(
            title: title,
            colors: colors,
            isDisabled: isDisabled,
            isLoading: isLoading,
            action: action,
            trailing: { EmptyView() }
        )
    }
}
