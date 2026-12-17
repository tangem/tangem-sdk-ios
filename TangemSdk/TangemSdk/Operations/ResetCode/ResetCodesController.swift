//
//  ResetCodesController.swift
//  TangemSdk
//
//  Created by [REDACTED_AUTHOR]
//  Copyright © 2021 Tangem AG. All rights reserved.
//

import Foundation
import Combine

public class ResetCodesController {
    public var cardIdDisplayFormat: CardIdDisplayFormat = .full

    private let resetService: ResetPinService
    private let viewDelegate: ResetCodesViewDelegate
    private let userCodeFlow: UserCodeFlow
    private let accessCodeSaver: AccessCodeSystemPasswordSaver

    private var bag = Set<AnyCancellable>()
    private var codeType: UserCodeType?
    private var completion: CompletionResult<String>?
    private var newCode: String = ""
    private var cardId: String?

    /// The intro and success texts are written for the access code only
    private var showsNewScreens: Bool {
        userCodeFlow.usesNewFlow && codeType == .accessCode
    }

    private var formattedCardId: String? {
        cardId.flatMap { CardIdFormatter(style: cardIdDisplayFormat).string(from: $0) }
    }

    init(
        resetService: ResetPinService,
        viewDelegate: ResetCodesViewDelegate,
        userCodeFlow: UserCodeFlow,
        accessCodeSaver: AccessCodeSystemPasswordSaver
    ) {
        self.resetService = resetService
        self.viewDelegate = viewDelegate
        self.userCodeFlow = userCodeFlow
        self.accessCodeSaver = accessCodeSaver
        bind()
    }

    deinit {
        Log.debug("ResetCodesController deinit")
    }

    public func start(codeType: UserCodeType, cardId: String?, completion: @escaping CompletionResult<String>) {
        self.cardId = cardId
        self.codeType = codeType
        self.completion = completion

        if showsNewScreens, userCodeFlow.showsResetCodesIntro {
            let request = ResetCodesIntroRequest(userCodeFlow: userCodeFlow) { [weak self] result in
                self?.handleIntro(result, codeType: codeType)
            }
            viewDelegate.setState(.intro(request))
        } else {
            requestCode(codeType)
        }
    }

    private func requestCode(_ codeType: UserCodeType) {
        // The flow retries after recoverable errors (rejected code, failed scan),
        // so the prompt must stay invokable
        let request = UserCodeRequest(
            type: codeType,
            cardId: formattedCardId,
            userCodeFlow: userCodeFlow,
            isOneShot: false
        ) { [weak self] result in
            self?.handleCodeInput(result)
        }
        viewDelegate.setState(.requestCode(request))
    }

    private func bind() {
        resetService
            .currentStatePublisher
            .dropFirst()
            .sink { [weak self] newState in
                guard let self else { return }

                switch newState {
                case .finished:
                    userCodeFlow.analytics.log(.resetCodesFinished)
                    let onFinish: () -> Void = { [weak self] in self?.handleContinue(.success(false)) }

                    if showsNewScreens {
                        let request = ResetCodesSuccessRequest(cardId: formattedCardId, userCodeFlow: userCodeFlow) { [weak self] in
                            self?.saveNewAccessCodeAndFinish()
                        }
                        viewDelegate.setState(.success(request))
                    } else {
                        viewDelegate.showAlert(
                            newState.messageTitle,
                            message: newState.messageBody,
                            buttonTitle: "common_ok".localized,
                            onContinue: onFinish
                        )
                    }
                default:
                    if let request = makeRequest(for: newState) {
                        viewDelegate.setState(.resetCodes(request))
                    }
                }
            }
            .store(in: &bag)

        resetService
            .errorPublisher
            .compactMap { $0 }
            .sink { [weak self] error in
                guard let self, let screen = resetService.currentState.screenIdentifier else { return }

                userCodeFlow.analytics.logScanFailure(error, on: screen)

                if let codeType, let reason = userCodeFlow.forgotCodePolicy.resetUnavailabilityReason(for: error, at: resetService.currentState, codeType: codeType) {
                    showResetUnavailableAlert(for: reason)
                }
            }
            .store(in: &bag)
    }

    private func showResetUnavailableAlert(for reason: UserCodeResetUnavailabilityReason) {
        userCodeFlow.analytics.log(.resetCodesUnavailable(reason: reason.analyticsReason))

        viewDelegate.showAlert(reason.title, message: reason.message, buttonTitle: reason.buttonTitle) { [weak self] in
            self?.finish(with: .failure(.userCancelled))
        }
    }

    private func saveNewAccessCodeAndFinish() {
        guard let resetPinCard = resetService.resetPinCard, !newCode.isEmpty else {
            handleContinue(.success(false))
            return
        }

        Task { @MainActor in
            await self.accessCodeSaver.save(
                self.newCode,
                cardId: resetPinCard.cardId,
                batchId: resetPinCard.batchId,
                onSaveRequested: { @MainActor in
                    self.userCodeFlow.analytics.deliver(.resetCodesAccessCodeSaveRequested)
                }
            )
            self.handleContinue(.success(false))
        }
    }

    private func makeRequest(for state: ResetPinService.State) -> ResetCodesRequest? {
        guard let codeType else { return nil }

        return ResetCodesRequest(
            type: codeType,
            state: state,
            cardId: formattedCardId,
            userCodeFlow: userCodeFlow
        ) { [weak self] result in
            self?.handleContinue(result)
        }
    }

    private func handleIntro(_ result: Result<Void, TangemSdkError>, codeType: UserCodeType) {
        switch result {
        case .success:
            requestCode(codeType)
        case .failure(let error):
            finish(with: .failure(error))
        }
    }

    private func handleCodeInput(_ result: Result<String, TangemSdkError>) {
        switch result {
        case .success(let code):
            do {
                try resetService.setAccessCode(code)
                newCode = code
            } catch {
                viewDelegate.showError(error.toTangemSdkError())
            }
        case .failure(let error):
            finish(with: .failure(error))
        }
    }

    private func handleContinue(_ result: Result<Bool, TangemSdkError>) {
        switch result {
        case .success(let shouldContinue):
            if shouldContinue {
                resetService.proceed(with: cardId)
            } else { // completed
                finish(with: .success(newCode))
            }
        case .failure(let error):
            finish(with: .failure(error))
        }
    }

    private func finish(with result: Result<String, TangemSdkError>) {
        guard let completion else { return }

        self.completion = nil
        viewDelegate.hide {
            completion(result)
        }
    }
}
