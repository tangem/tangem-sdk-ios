//
//  ResetCodesScreen.swift
//  TangemSdk
//
//  Created by [REDACTED_AUTHOR]
//  Copyright © 2021 Tangem AG. All rights reserved.
//

import SwiftUI

struct ResetCodesScreen: View {
    @EnvironmentObject var viewModel: ResetCodesViewModel
    @EnvironmentObject var style: TangemSdkStyle
    @Environment(\.userCodeFlow) private var userCodeFlow

    var body: some View {
        mainView
            .transition(AnyTransition
                .identity
                .combined(with: .opacity))
            .environmentObject(style)
    }

    @ViewBuilder
    private var mainView: some View {
        switch viewModel.viewState {
        case .requestCode(let request):
            let screen = TangemSdkIdentifier.Screen.resetCodesNewCode

            ChangeUserCodeView(
                type: request.type,
                title: request.type.enterNewCodeTitle,
                cardId: request.cardId ?? "",
                placeholder: request.type.name,
                confirmationPlaceholder: request.type.confirmCodeTitle,
                completion: { result in
                    userCodeFlow?.deliverTap(for: result, on: screen)
                    request.handle(result)
                }
            )
            .userCodeScreen(screen, flow: userCodeFlow)

        case .resetCodes(let request):
            let screen = request.state.screenIdentifier

            ResetUserCodesView(
                title: request.type.resetCodeTitle,
                cardId: request.cardId ?? "",
                card: request.state.cardType,
                messageTitle: request.state.messageTitle,
                messageBody: request.state.messageBody,
                completion: { result in
                    if let screen {
                        userCodeFlow?.deliverTap(for: result, on: screen)
                    }
                    request.handle(result)
                }
            )
            .userCodeScreen(screen, flow: userCodeFlow)

        default:
            EmptyView()
        }
    }
}

// MARK: - Previews

#Preview {
    ResetCodesScreen()
        .environmentObject(ResetCodesViewModel(viewState: .empty))
        .environmentObject(TangemSdkStyle())
}
