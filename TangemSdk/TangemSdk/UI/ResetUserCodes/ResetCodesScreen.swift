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
        if userCodeFlow?.usesNewFlow == true {
            NavigationStack {
                mainView
                    .userCodePage()
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        if let toolbar = toolbarState {
                            UserCodeToolbarItems(supportScreen: toolbar.screen, onClose: toolbar.onClose)
                        }
                    }
            }
            .environment(\.hostsUserCodeToolbar, true)
            .environmentObject(style.withUserCodeDesign())
        } else {
            mainView
                .transition(AnyTransition
                    .identity
                    .combined(with: .opacity))
                .environmentObject(style)
        }
    }

    @ViewBuilder
    private var mainView: some View {
        switch viewModel.viewState {
        case .intro(let request):
            let screen = TangemSdkIdentifier.Screen.resetCodesIntro

            ResetCodesIntroView(completion: { result in
                userCodeFlow?.deliverTap(for: result, on: screen)
                request.handle(result)
            })
            .userCodeScreen(screen, flow: userCodeFlow)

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

        case .success(let request):
            let screen = TangemSdkIdentifier.Screen.resetCodesSuccess

            ResetCodesSuccessView(cardId: request.cardId, onFinish: {
                userCodeFlow?.deliver(.buttonTapped(.finish, screen: screen))
                request.finish()
            })
            .userCodeScreen(screen, flow: userCodeFlow)

        case .empty:
            EmptyView()
        }
    }

    private var toolbarState: (screen: TangemSdkIdentifier.Screen, onClose: () -> Void)? {
        switch viewModel.viewState {
        case .intro(let request):
            let screen = TangemSdkIdentifier.Screen.resetCodesIntro
            return (screen, { close(on: screen, request.handle) })
        case .requestCode(let request):
            let screen = TangemSdkIdentifier.Screen.resetCodesNewCode
            return (screen, { close(on: screen, request.handle) })
        case .resetCodes(let request):
            guard let screen = request.state.screenIdentifier else { return nil }
            return (screen, { close(on: screen, request.handle) })
        case .success, .empty:
            return nil
        }
    }

    private func close<Value>(on screen: TangemSdkIdentifier.Screen, _ handle: (Result<Value, TangemSdkError>) -> Void) {
        let result = Result<Value, TangemSdkError>.failure(.userCancelled)
        userCodeFlow?.deliverTap(for: result, on: screen)
        handle(result)
    }
}

// MARK: - Previews

#Preview {
    ResetCodesScreen()
        .environmentObject(ResetCodesViewModel(viewState: .empty))
        .environmentObject(TangemSdkStyle())
}
