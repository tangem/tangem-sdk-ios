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
                userCodeFlow?.analytics.deliverTap(for: result, on: screen)
                request.handle(result)
            })
            .userCodeScreen(screen, flow: userCodeFlow)

        case .requestCode(let request):
            let screen = TangemSdkIdentifier.Screen.resetCodesNewCode

            ChangeUserCodeView(
                type: request.type,
                title: request.type.enterNewCodeTitle,
                cardId: newCodeSubtitle(for: request),
                placeholder: request.type.name,
                confirmationPlaceholder: request.type.confirmCodeTitle,
                completion: { result in
                    userCodeFlow?.analytics.deliverTap(for: result, on: screen)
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
                backupCardName: backupCardName(for: request.type),
                messageTitle: stepTitle(for: request),
                messageBody: stepMessage(for: request),
                completion: { result in
                    if let screen {
                        userCodeFlow?.analytics.deliverTap(for: result, on: screen)
                    }
                    request.handle(result)
                }
            )
            .userCodeScreen(screen, flow: userCodeFlow)

        case .success(let request):
            ResetCodesSuccessView(request: request, screen: .resetCodesSuccess)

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

    private func usesNewTexts(for type: UserCodeType) -> Bool {
        userCodeFlow?.usesNewFlow == true && type == .accessCode
    }

    private func newCodeSubtitle(for request: UserCodeRequest) -> String {
        guard usesNewTexts(for: request.type) else {
            return request.cardId ?? ""
        }

        guard let cardId = request.cardId, !cardId.isEmpty else {
            return "user_code_change_subtitle".localized
        }

        return "user_code_change_subtitle_with_card_format".localized(cardId)
    }

    private func backupCardName(for type: UserCodeType) -> String {
        usesNewTexts(for: type)
            ? "reset_codes_backup_device".localized
            : "reset_codes_linked_card".localized
    }

    private func stepTitle(for request: ResetCodesRequest) -> String {
        guard usesNewTexts(for: request.type) else {
            return request.state.messageTitle
        }

        let cardId = request.cardId.flatMap { $0.isEmpty ? nil : $0 }

        switch (request.state, cardId) {
        case (.needScanResetCard, .some(let cardId)):
            return "reset_codes_prepare_device_title_format".localized(cardId)
        case (.needScanResetCard, .none):
            return "reset_codes_prepare_device_title".localized
        case (.needScanConfirmationCard, _):
            return "reset_codes_prepare_backup_title".localized
        case (.needWriteResetCard, .some(let cardId)):
            return "reset_codes_prepare_device_again_title_format".localized(cardId)
        case (.needWriteResetCard, .none):
            return "reset_codes_prepare_device_again_title".localized
        case (.needCode, _), (.finished, _):
            return request.state.messageTitle
        }
    }

    private func stepMessage(for request: ResetCodesRequest) -> String {
        let state = request.state

        guard usesNewTexts(for: request.type) else {
            return state.messageBody
        }

        switch state {
        case .needScanResetCard, .needWriteResetCard:
            return "reset_codes_prepare_device_message".localized
        case .needScanConfirmationCard:
            return "reset_codes_prepare_backup_message".localized
        case .needCode, .finished:
            return state.messageBody
        }
    }

    private func close<Value>(on screen: TangemSdkIdentifier.Screen, _ handle: (Result<Value, TangemSdkError>) -> Void) {
        let result = Result<Value, TangemSdkError>.failure(.userCancelled)
        userCodeFlow?.analytics.deliverTap(for: result, on: screen)
        handle(result)
    }
}

// MARK: - Previews

#Preview {
    ResetCodesScreen()
        .environmentObject(ResetCodesViewModel(viewState: .empty))
        .environmentObject(TangemSdkStyle())
}
