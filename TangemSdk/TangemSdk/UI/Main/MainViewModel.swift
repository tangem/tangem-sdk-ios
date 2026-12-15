//
//  MainViewModel.swift
//  TangemSdk
//
//  Created by [REDACTED_AUTHOR]
//  Copyright © 2021 Tangem AG. All rights reserved.
//

import Foundation

typealias MainViewModel = ViewModel<SessionViewState>

extension MainViewModel {
    func handleWelcomeBackResult(request: UserCodeRequest, result: Result<Bool, TangemSdkError>) {
        switch result {
        case .success(true):
            request.acknowledgeWelcomeBack()
            viewState = .requestCode(request)
        case .success(false), .failure:
            request.cancel()
        }
    }

    func handleWelcomeBackResult(request: WelcomeBackRequest, result: Result<Bool, TangemSdkError>) {
        switch result {
        case .success(true):
            request.confirm()
        case .success(false), .failure:
            request.cancel()
        }
    }
}

@MainActor
extension MainViewModel {
    func showsEdgeSpacesHint(for request: UserCodeRequest) -> Bool {
        request.userCodeFlow.edgeSpacesTracker.hasEdgeSpaces(for: request.type)
    }

    func handleEnterCodeResult(
        request: UserCodeRequest,
        result: Result<String, TangemSdkError>,
        inputMethod: TangemSdkIdentifier.InputMethod
    ) {
        let flow = request.userCodeFlow
        let normalizer = UserCodeNormalizer(keepsAccessCodeEdgeSpaces: flow.keepsAccessCodeEdgeSpaces)

        flow.edgeSpacesTracker.track(result, type: request.type)
        flow.analytics.deliverEnterCodeResult(result, type: request.type, inputMethod: inputMethod)
        request.handle(result.map { normalizer.normalize($0, type: request.type) })
    }
}
