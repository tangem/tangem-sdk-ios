//
//  MainScreen.swift
//  TangemSdk
//
//  Created by [REDACTED_AUTHOR]
//  Copyright © 2021 Tangem AG. All rights reserved.
//

import SwiftUI

struct MainScreen: View {
    @EnvironmentObject var viewModel: MainViewModel
    @EnvironmentObject var style: TangemSdkStyle

    var body: some View {
        mainView
            .transition(AnyTransition
                .identity
                .combined(with: .opacity))
            .environmentObject(style)
    }

    @ViewBuilder
    private var mainView: some View {
        Group {
            switch viewModel.viewState {
            case .scan:
                ReadView()
                    .transition(.opacity.animation(.easeInOut))

            case .requestCode(let request):
                requestCodeView(request: request)

            case .welcomeBack(let request):
                WelcomeBackView(userCodeFlow: request.userCodeFlow) { result in
                    viewModel.handleWelcomeBackResult(request: request, result: result)
                }
                .transition(.opacity.animation(.easeInOut))

            case .requestCodeChange(let request):
                let screen = TangemSdkIdentifier.Screen.changeUserCodeNewCode

                ChangeUserCodeView(
                    type: request.type,
                    title: request.type.changeCodeTitle,
                    cardId: request.cardId ?? "",
                    placeholder: request.type.enterNewCodeTitle,
                    confirmationPlaceholder: request.type.confirmCodeTitle,
                    completion: { result in
                        request.userCodeFlow.analytics.deliverTap(for: result, on: screen)
                        request.handle(result)
                    }
                )
                .userCodeScreen(screen, flow: request.userCodeFlow, codeType: request.type)
                .transition(.opacity.animation(.easeInOut))

            case .changeUserCodeSuccess(let request):
                NavigationStack {
                    ResetCodesSuccessView(request: request, screen: .changeUserCodeSuccess)
                        .userCodePage()
                        .navigationBarTitleDisplayMode(.inline)
                }
                .environmentObject(style.withUserCodeDesign())
                .transition(.opacity.animation(.easeInOut))

            case .empty:
                EmptyView()

            default:
                indicatorView(viewModel.viewState.indicatorState!)
                    .transition(.opacity.animation(.easeInOut))
            }
        }
    }

    @ViewBuilder
    private func requestCodeView(request: UserCodeRequest) -> some View {
        if request.showWelcomeBackWarning {
            WelcomeBackView(userCodeFlow: request.userCodeFlow) { result in
                viewModel.handleWelcomeBackResult(request: request, result: result)
            }
            .transition(.opacity.animation(.easeInOut))
        } else {
            EnterUserCodeView(
                title: request.type.enterCodeTitle,
                subtitle: enterCodeSubtitle(for: request),
                placeholder: request.type.name,
                forgotCodeAvailability: request.forgotCodeAvailability,
                showsEdgeSpacesHint: viewModel.showsEdgeSpacesHint(for: request),
                completion: { result, inputMethod in
                    viewModel.handleEnterCodeResult(request: request, result: result, inputMethod: inputMethod)
                }
            )
            .userCodeScreen(.enterUserCode, flow: request.userCodeFlow)
            .id(ObjectIdentifier(request))
            .transition(.opacity.animation(.easeInOut))
        }
    }

    private func enterCodeSubtitle(for request: UserCodeRequest) -> String {
        guard request.userCodeFlow.usesNewEnterCodeScreen else {
            return request.cardId ?? ""
        }

        guard let cardId = request.cardId else {
            return "user_code_request_subtitle".localized
        }

        return "user_code_request_subtitle_with_card_format".localized(cardId)
    }

    @ViewBuilder
    private func indicatorView(_ state: IndicatorView.ViewState) -> some View {
        GeometryReader { geo in

            let sheetHeight = UIScreen.main.isZoomedMode && UIScreen.main.scale < 3 ? Constants.nfcSheetHeightZoomed : Constants.nfcSheetHeight
            let availableSpace = min(geo.size.width, geo.size.height - sheetHeight, Constants.indicatorMaxSize)
            let indicatorSize = availableSpace * 0.8

            VStack {
                Spacer()
                HStack {
                    Spacer()
                    IndicatorView(state: state)
                        .frame(width: indicatorSize, height: indicatorSize)
                    Spacer()
                }
                Spacer()
            }
            .padding(.bottom, sheetHeight)
        }
    }
}

private extension MainScreen {
    enum Constants {
        static let indicatorMaxSize: CGFloat = 280
        static let nfcSheetHeightZoomed: CGFloat = 310 // iPhone 7
        static let nfcSheetHeight: CGFloat = 390
    }
}

// MARK: - Previews

#Preview {
    MainScreen()
        .environmentObject(MainViewModel(viewState: .scan))
        .environmentObject(TangemSdkStyle())
}

private extension SessionViewState {
    var indicatorState: IndicatorView.ViewState? {
        switch self {
        case .default:
            return .spinner

        case .delay(let remaining, let total):
            return .delay(
                currentValue: CGFloat(remaining),
                totalValue: CGFloat(total)
            )

        case .progress(let progress):
            return .progress(progress: progress)

        default:
            return nil
        }
    }
}
