//
//  ResetCodesFlowTests.swift
//  TangemSdkTests
//
//  Created by [REDACTED_AUTHOR]
//  Copyright © 2026 Tangem AG. All rights reserved.
//

import Combine
import Foundation
import os
import UIKit
import XCTest
@testable import TangemSdk

@MainActor
final class ResetCodesFlowTests: XCTestCase {
    func testControllerHandsFlowToRequests() {
        for codeType in [UserCodeType.accessCode, .passcode] {
            let flow = makeNewFlow()
            let viewDelegate = RecordingResetCodesViewDelegate()
            let controller = ResetCodesController(
                resetService: ResetPinService(config: Config()),
                viewDelegate: viewDelegate,
                userCodeFlow: flow,
                accessCodeSaver: AccessCodeSystemPasswordSaver(config: Config(), reason: .reset)
            )

            controller.start(codeType: codeType, cardId: nil) { _ in }

            guard case .requestCode(let request) = viewDelegate.states.first else {
                return XCTFail("Expected a code request")
            }
            XCTAssertTrue(request.userCodeFlow === flow)
        }
    }

    func testDefaultDelegateTakesFlowFromFirstRequest() {
        let flow = makeNewFlow()
        let viewDelegate = makeDefaultViewDelegate()

        viewDelegate.apply(.requestCode(makeRequest(flow: flow)))
        viewDelegate.apply(.requestCode(makeRequest(flow: makeOldFlow())))

        XCTAssertTrue(viewDelegate.userCodeFlow === flow)
    }

    func testResetScreenKeepsItsPresentation() {
        for flow in [makeNewFlow(), makeOldFlow()] {
            let viewDelegate = makeDefaultViewDelegate()
            viewDelegate.apply(.requestCode(makeRequest(flow: flow)))

            XCTAssertTrue(viewDelegate.makeScreen().isModalInPresentation)
        }
    }

    func testResetObjectsDeinitAfterCancel() async {
        let logger = DeinitLogger(expected: [
            "ResetCodesController deinit",
            "ResetPinService deinit",
            "BaseViewDelegate deinit",
        ])
        let previousConfig = Log.config
        Log.config = .custom(logLevel: [.debug], loggers: [ConsoleLogger(), logger])
        defer { Log.config = previousConfig }

        let completed = expectation(description: "Reset completed")
        completed.assertForOverFulfill = false
        let viewDelegate = ForwardingResetCodesViewDelegate(base: makeDefaultViewDelegate())
        var controller: ResetCodesController? = ResetCodesController(
            resetService: ResetPinService(config: Config()),
            viewDelegate: viewDelegate,
            userCodeFlow: makeNewFlow(),
            accessCodeSaver: AccessCodeSystemPasswordSaver(config: Config(), reason: .reset)
        )
        controller?.start(codeType: .accessCode, cardId: nil) { _ in completed.fulfill() }

        guard case .requestCode(let request) = viewDelegate.states.first else {
            return XCTFail("Expected a code request")
        }
        request.handle(.failure(.userCancelled))
        await fulfillment(of: [completed], timeout: 2)
        controller = nil
        viewDelegate.base = nil

        await fulfillment(of: [logger.deinitsLogged], timeout: 2)
    }

    func testFlowInEnvironmentDeinitsAfterScreenIsReleased() {
        weak var weakFlow: UserCodeFlow?

        autoreleasepool {
            let flow = makeNewFlow()
            weakFlow = flow
            let viewDelegate = makeDefaultViewDelegate()
            viewDelegate.apply(.requestCode(makeRequest(flow: flow)))

            let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
            window.rootViewController = viewDelegate.makeScreen()
            window.isHidden = false
            window.layoutIfNeeded()

            window.rootViewController = nil
            window.isHidden = true
        }

        // SwiftUI tears the hosted view down on a later run loop pass
        let released = expectation(for: NSPredicate { _, _ in weakFlow == nil }, evaluatedWith: nil)
        wait(for: [released], timeout: 10)
    }

    func testIntroOpensTheFlowOnlyInTheNewFlowWithTheIntroOn() {
        let cases: [(flow: UserCodeFlow, codeType: UserCodeType, expectsIntro: Bool)] = [
            (makeNewFlow(showsIntro: true), .accessCode, true),
            (makeNewFlow(showsIntro: false), .accessCode, false),
            (makeOldFlow(showsIntro: true), .accessCode, false),
            (makeNewFlow(showsIntro: true), .passcode, false),
        ]

        for (flow, codeType, expectsIntro) in cases {
            let viewDelegate = RecordingResetCodesViewDelegate()
            let controller = makeController(viewDelegate: viewDelegate, flow: flow)

            controller.start(codeType: codeType, cardId: nil) { _ in }

            if case .intro = viewDelegate.states.first {
                XCTAssertTrue(expectsIntro)
            } else if case .requestCode = viewDelegate.states.first {
                XCTAssertFalse(expectsIntro)
            } else {
                XCTFail("Unexpected first state")
            }
        }
    }

    func testIntroProceedAsksForTheNewCode() {
        let viewDelegate = RecordingResetCodesViewDelegate()
        let controller = makeController(viewDelegate: viewDelegate, flow: makeNewFlow(showsIntro: true))
        controller.start(codeType: .accessCode, cardId: nil) { _ in }

        guard case .intro(let request) = viewDelegate.states.first else {
            return XCTFail("Expected the intro")
        }
        request.proceed()

        guard case .requestCode = viewDelegate.states.last else {
            return XCTFail("Expected a code request")
        }
        XCTAssertEqual(viewDelegate.states.count, 2)
    }

    func testIntroCancelEndsTheFlow() {
        let viewDelegate = RecordingResetCodesViewDelegate()
        let controller = makeController(viewDelegate: viewDelegate, flow: makeNewFlow(showsIntro: true))
        var result: Result<String, TangemSdkError>?
        controller.start(codeType: .accessCode, cardId: nil) { result = $0 }

        guard case .intro(let request) = viewDelegate.states.first else {
            return XCTFail("Expected the intro")
        }
        request.cancel()
        request.proceed()

        guard case .failure(.userCancelled) = result else {
            return XCTFail("Expected a cancel")
        }
        XCTAssertEqual(viewDelegate.states.count, 1)
    }

    func testFinishedShowsSuccessInTheNewFlow() {
        let resetService = ScriptedResetPinService()
        let viewDelegate = RecordingResetCodesViewDelegate()
        let controller = makeController(viewDelegate: viewDelegate, resetService: resetService, flow: makeNewFlow())
        var result: Result<String, TangemSdkError>?
        controller.start(codeType: .accessCode, cardId: nil) { result = $0 }

        resetService.states.send(.finished)

        guard case .success(let request) = viewDelegate.states.last else {
            return XCTFail("Expected the success screen")
        }
        XCTAssertTrue(viewDelegate.alerts.isEmpty)

        request.finish()

        guard case .success = result else {
            return XCTFail("Expected the flow to finish")
        }
    }

    func testFinishedKeepsTheAlertInTheOldFlowAndForThePasscode() {
        let cases: [(flow: UserCodeFlow, codeType: UserCodeType)] = [
            (makeOldFlow(), .accessCode),
            (makeNewFlow(), .passcode),
        ]

        for (flow, codeType) in cases {
            let resetService = ScriptedResetPinService()
            let viewDelegate = RecordingResetCodesViewDelegate()
            let controller = makeController(viewDelegate: viewDelegate, resetService: resetService, flow: flow)
            controller.start(codeType: codeType, cardId: nil) { _ in }

            resetService.states.send(.finished)

            XCTAssertEqual(viewDelegate.alerts.count, 1)
            guard case .requestCode = viewDelegate.states.last else {
                return XCTFail("Expected no success screen")
            }
        }
    }

    func testFinishingTheSuccessScreenEndsTheFlowWithTheNewAccessCode() async {
        let resetService = ScriptedResetPinService()
        let viewDelegate = RecordingResetCodesViewDelegate()
        let controller = makeController(viewDelegate: viewDelegate, resetService: resetService, flow: makeNewFlow())
        let completed = expectation(description: "Reset completed")
        var result: Result<String, TangemSdkError>?
        controller.start(codeType: .accessCode, cardId: "AB01000000045060") { flowResult in
            result = flowResult
            completed.fulfill()
        }

        guard case .requestCode(let codeRequest) = viewDelegate.states.first else {
            return XCTFail("Expected a code request")
        }
        codeRequest.handle(.success("123456"))
        resetService.states.send(.finished)

        guard case .success(let successRequest) = viewDelegate.states.last else {
            return XCTFail("Expected the success screen")
        }
        successRequest.finish()
        await fulfillment(of: [completed], timeout: 2)

        guard case .success("123456") = result else {
            return XCTFail("Expected the flow to finish with the new access code")
        }
    }

    func testFinishingTheSuccessScreenLogsTheSaveRequestAndSavesTheNewAccessCode() async {
        let analytics = UserCodeHandlerMock()
        let store = AccessCodeStoreSpy()
        let saved = await finishSuccessScreen(savesAccessCode: true, analytics: analytics, store: store)

        XCTAssertEqual(analytics.events.filter { $0 == .resetCodesAccessCodeSaveRequested }.count, 1)
        XCTAssertEqual(saved, [AccessCodeStoreSpy.SavedCode(user: "Tangem ••5060", password: "123456", domain: "tangem.com")])
    }

    func testFinishingTheSuccessScreenLogsNoSaveRequestWhileSavingIsOff() async {
        let analytics = UserCodeHandlerMock()
        let store = AccessCodeStoreSpy()
        let saved = await finishSuccessScreen(savesAccessCode: false, analytics: analytics, store: store)

        XCTAssertFalse(analytics.events.contains(.resetCodesAccessCodeSaveRequested))
        XCTAssertEqual(saved, [])
    }

    func testFinishedIsLoggedOnce() {
        let analytics = UserCodeHandlerMock()
        let flow = UserCodeFlow(usesNewFlow: true, showsResetCodesIntro: false, supportHandler: nil, analyticsHandler: analytics)
        let resetService = ScriptedResetPinService()
        let viewDelegate = RecordingResetCodesViewDelegate()
        let controller = makeController(viewDelegate: viewDelegate, resetService: resetService, flow: flow)
        controller.start(codeType: .accessCode, cardId: nil) { _ in }

        resetService.states.send(.finished)

        XCTAssertEqual(analytics.events, [.resetCodesFinished])
    }

    func testScanFailureIsLoggedWithItsScreen() {
        let analytics = UserCodeHandlerMock()
        let flow = UserCodeFlow(usesNewFlow: true, showsResetCodesIntro: false, supportHandler: nil, analyticsHandler: analytics)
        let resetService = ScriptedResetPinService()
        let viewDelegate = RecordingResetCodesViewDelegate()
        let controller = makeController(viewDelegate: viewDelegate, resetService: resetService, flow: flow)
        controller.start(codeType: .accessCode, cardId: nil) { _ in }

        resetService.states.send(.needScanConfirmationCard)
        resetService.errors.send(.userCancelled)
        resetService.errors.send(.nfcTimeout)
        resetService.states.send(.needWriteResetCard)
        resetService.errors.send(.unknownError)

        XCTAssertEqual(analytics.events, [
            .resetCodesScanCancelled(screen: .resetCodesScanConfirmationCard),
            .resetCodesScanTimedOut(screen: .resetCodesScanConfirmationCard),
            .resetCodesScanFailed(errorCode: TangemSdkError.unknownError.code, screen: .resetCodesWriteResetCard),
        ])
    }

    func testFirstScanOfACardThatCannotResetShowsTheAlertAndCancelsTheFlow() {
        let cases: [(error: TangemSdkError, reason: UserCodeResetUnavailabilityReason, reported: TangemSdkIdentifier.ResetUnavailableReason)] = [
            (.noActiveBackup, .noBackup, .noBackup),
            (.notSupportedFirmwareVersion, .noBackup, .noBackup),
            (.userCodeRecoveryDisabled, .recoveryDisabled, .recoveryDisabled),
        ]

        for (error, reason, reported) in cases {
            let analytics = UserCodeHandlerMock()
            let resetService = ScriptedResetPinService()
            let viewDelegate = RecordingResetCodesViewDelegate()
            let flow = makeFlow(usesNewEnterCodeScreen: true, analyticsHandler: analytics)
            let controller = makeController(viewDelegate: viewDelegate, resetService: resetService, flow: flow)
            var result: Result<String, TangemSdkError>?
            controller.start(codeType: .accessCode, cardId: nil) { result = $0 }

            resetService.states.send(.needScanResetCard)
            resetService.errors.send(error)

            XCTAssertEqual(analytics.events, [
                .resetCodesScanFailed(errorCode: error.code, screen: .resetCodesScanResetCard),
                .resetCodesUnavailable(reason: reported),
            ])
            XCTAssertEqual(viewDelegate.alerts.map(\.title), [reason.title])
            XCTAssertEqual(viewDelegate.alerts.map(\.message), [reason.message])
            XCTAssertEqual(viewDelegate.alerts.map(\.buttonTitle), [reason.buttonTitle])
            XCTAssertNil(result)

            viewDelegate.alerts.first?.onContinue()

            guard case .failure(.userCancelled) = result else {
                XCTFail("Expected the flow to be cancelled after \(error)")
                continue
            }
        }
    }

    func testFirstScanOfACardThatCannotResetKeepsThePasscodeResetAsBefore() {
        for error in [TangemSdkError.noActiveBackup, .userCodeRecoveryDisabled] {
            let resetService = ScriptedResetPinService()
            let viewDelegate = RecordingResetCodesViewDelegate()
            let flow = makeFlow(usesNewEnterCodeScreen: true)
            let controller = makeController(viewDelegate: viewDelegate, resetService: resetService, flow: flow)
            var result: Result<String, TangemSdkError>?
            controller.start(codeType: .passcode, cardId: nil) { result = $0 }

            resetService.states.send(.needScanResetCard)
            resetService.errors.send(error)

            XCTAssertTrue(viewDelegate.alerts.isEmpty)
            XCTAssertNil(result)
        }
    }

    func testScanOfAConfirmationCardWithRecoveryTurnedOffKeepsTheFlow() {
        let resetService = ScriptedResetPinService()
        let viewDelegate = RecordingResetCodesViewDelegate()
        let controller = makeController(viewDelegate: viewDelegate, resetService: resetService, flow: makeFlow(usesNewEnterCodeScreen: true))
        var result: Result<String, TangemSdkError>?
        controller.start(codeType: .accessCode, cardId: nil) { result = $0 }

        resetService.states.send(.needScanConfirmationCard)
        resetService.errors.send(.userCodeRecoveryDisabled)

        XCTAssertTrue(viewDelegate.alerts.isEmpty)
        XCTAssertNil(result)
    }

    func testFirstScanFailureShowsNoAlertWithTheOldEnterCodeScreen() {
        let resetService = ScriptedResetPinService()
        let viewDelegate = RecordingResetCodesViewDelegate()
        let controller = makeController(viewDelegate: viewDelegate, resetService: resetService, flow: makeFlow(usesNewEnterCodeScreen: false))
        var result: Result<String, TangemSdkError>?
        controller.start(codeType: .accessCode, cardId: nil) { result = $0 }

        resetService.states.send(.needScanResetCard)
        resetService.errors.send(.noActiveBackup)

        XCTAssertTrue(viewDelegate.alerts.isEmpty)
        XCTAssertNil(result)
    }

    func testFirstScanFailureUnrelatedToTheResetShowsNoAlert() {
        let resetService = ScriptedResetPinService()
        let viewDelegate = RecordingResetCodesViewDelegate()
        let controller = makeController(viewDelegate: viewDelegate, resetService: resetService, flow: makeFlow(usesNewEnterCodeScreen: true))
        var result: Result<String, TangemSdkError>?
        controller.start(codeType: .accessCode, cardId: nil) { result = $0 }

        resetService.states.send(.needScanResetCard)
        resetService.errors.send(.nfcTimeout)

        XCTAssertTrue(viewDelegate.alerts.isEmpty)
        XCTAssertNil(result)
    }

    func testAlertContinuesAtOnceWithoutAScreen() {
        let viewDelegate = makeDefaultViewDelegate()
        var hasContinued = false

        viewDelegate.showAlert("Title", message: "Message", buttonTitle: "Button") { hasContinued = true }

        XCTAssertTrue(hasContinued)
    }

    func testNewStatesHandTheFlowToTheDefaultDelegate() {
        let flow = makeNewFlow()
        let states: [ResetCodesViewState] = [
            .intro(ResetCodesIntroRequest(userCodeFlow: flow) { _ in }),
            .success(ResetCodesSuccessRequest(cardId: nil, userCodeFlow: flow) {}),
        ]

        for state in states {
            let viewDelegate = makeDefaultViewDelegate()
            viewDelegate.apply(state)

            XCTAssertTrue(viewDelegate.userCodeFlow === flow)
        }
    }

    func testFailedPresentationCancelsTheIntro() {
        let viewDelegate = makeDefaultViewDelegate()
        var result: Result<Void, TangemSdkError>?
        viewDelegate.apply(.intro(ResetCodesIntroRequest(userCodeFlow: makeNewFlow()) { result = $0 }))

        viewDelegate.presentationDidFail()

        guard case .failure(.userCancelled) = result else {
            return XCTFail("Expected a cancel")
        }
    }

    func testFailedPresentationFinishesTheSuccess() {
        let viewDelegate = makeDefaultViewDelegate()
        var isFinished = false
        viewDelegate.apply(.success(ResetCodesSuccessRequest(cardId: nil, userCodeFlow: makeNewFlow()) { isFinished = true }))

        viewDelegate.presentationDidFail()

        XCTAssertTrue(isFinished)
    }

    func testResetObjectsDeinitAfterSuccess() async {
        let logger = DeinitLogger(expected: [
            "ResetCodesController deinit",
            "ResetPinService deinit",
            "BaseViewDelegate deinit",
        ])
        let previousConfig = Log.config
        Log.config = .custom(logLevel: [.debug], loggers: [ConsoleLogger(), logger])
        defer { Log.config = previousConfig }

        let completed = expectation(description: "Reset completed")
        var resetService: ScriptedResetPinService? = ScriptedResetPinService()
        let viewDelegate = ForwardingResetCodesViewDelegate(base: makeDefaultViewDelegate())
        let flow = makeNewFlow()
        var controller: ResetCodesController? = ResetCodesController(
            resetService: resetService!,
            viewDelegate: viewDelegate,
            userCodeFlow: flow,
            accessCodeSaver: AccessCodeSystemPasswordSaver(config: Config(), reason: .reset)
        )
        controller?.start(codeType: .accessCode, cardId: nil) { _ in completed.fulfill() }

        resetService?.states.send(.finished)
        resetService = nil
        guard case .success(let request) = viewDelegate.states.last else {
            return XCTFail("Expected the success screen")
        }
        request.finish()
        await fulfillment(of: [completed], timeout: 2)
        controller = nil
        viewDelegate.base = nil

        await fulfillment(of: [logger.deinitsLogged], timeout: 2)
    }

    func testResetObjectsDeinitAfterIntroCancel() async {
        let logger = DeinitLogger(expected: [
            "ResetCodesController deinit",
            "ResetPinService deinit",
            "BaseViewDelegate deinit",
        ])
        let previousConfig = Log.config
        Log.config = .custom(logLevel: [.debug], loggers: [ConsoleLogger(), logger])
        defer { Log.config = previousConfig }

        let completed = expectation(description: "Reset completed")
        completed.assertForOverFulfill = false
        let viewDelegate = ForwardingResetCodesViewDelegate(base: makeDefaultViewDelegate())
        var controller: ResetCodesController? = ResetCodesController(
            resetService: ResetPinService(config: Config()),
            viewDelegate: viewDelegate,
            userCodeFlow: makeNewFlow(showsIntro: true),
            accessCodeSaver: AccessCodeSystemPasswordSaver(config: Config(), reason: .reset)
        )
        controller?.start(codeType: .accessCode, cardId: nil) { _ in completed.fulfill() }

        guard case .intro(let request) = viewDelegate.states.first else {
            return XCTFail("Expected the intro")
        }
        request.cancel()
        await fulfillment(of: [completed], timeout: 2)
        controller = nil
        viewDelegate.base = nil

        await fulfillment(of: [logger.deinitsLogged], timeout: 2)
    }

    private func finishSuccessScreen(
        savesAccessCode: Bool,
        analytics: UserCodeHandlerMock,
        store: AccessCodeStoreSpy
    ) async -> [AccessCodeStoreSpy.SavedCode] {
        var config = Config()
        config.passwordManagerDomain = "tangem.com"
        config.showsResetCodesIntro = savesAccessCode
        let resetService = ScriptedResetPinService()
        resetService.scriptedResetPinCard = makeResetPinCard()
        let viewDelegate = RecordingResetCodesViewDelegate()
        let controller = makeController(
            viewDelegate: viewDelegate,
            resetService: resetService,
            flow: makeNewFlow(analyticsHandler: analytics),
            accessCodeSaver: AccessCodeSystemPasswordSaver(config: config, reason: .reset, passwordManagerFactory: store)
        )
        let completed = expectation(description: "Reset completed")
        controller.start(codeType: .accessCode, cardId: "AB01000000045060") { _ in completed.fulfill() }

        guard case .requestCode(let codeRequest) = viewDelegate.states.first else {
            XCTFail("Expected a code request")
            return []
        }
        codeRequest.handle(.success("123456"))
        resetService.states.send(.finished)

        guard case .success(let successRequest) = viewDelegate.states.last else {
            XCTFail("Expected the success screen")
            return []
        }
        successRequest.finish()
        await fulfillment(of: [completed], timeout: 2)

        return store.saved
    }

    private func makeController(
        viewDelegate: ResetCodesViewDelegate,
        resetService: ResetPinService = ResetPinService(config: Config()),
        flow: UserCodeFlow,
        accessCodeSaver: AccessCodeSystemPasswordSaver = AccessCodeSystemPasswordSaver(config: Config(), reason: .reset)
    ) -> ResetCodesController {
        ResetCodesController(
            resetService: resetService,
            viewDelegate: viewDelegate,
            userCodeFlow: flow,
            accessCodeSaver: accessCodeSaver
        )
    }

    private func makeResetPinCard() -> ResetPinCard {
        ResetPinCard(
            cardId: "AB01000000045060",
            batchId: "AC17",
            backupKey: Data(),
            attestSignature: Data(),
            token: Data(),
            isAccessCodeSet: true,
            isPasscodeSet: false
        )
    }

    private func makeDefaultViewDelegate() -> DefaultResetCodesViewDelegate {
        let viewDelegate = DefaultViewDelegateFactory(style: TangemSdkStyle()).makeResetCodesViewDelegate()
        return viewDelegate as! DefaultResetCodesViewDelegate
    }

    private func makeNewFlow(showsIntro: Bool = false, analyticsHandler: TangemSdkAnalyticsHandler? = nil) -> UserCodeFlow {
        UserCodeFlow(usesNewFlow: true, showsResetCodesIntro: showsIntro, supportHandler: nil, analyticsHandler: analyticsHandler)
    }

    private func makeFlow(usesNewEnterCodeScreen: Bool, analyticsHandler: TangemSdkAnalyticsHandler? = nil) -> UserCodeFlow {
        UserCodeFlow(
            usesNewFlow: false,
            showsResetCodesIntro: false,
            usesNewEnterCodeScreen: usesNewEnterCodeScreen,
            supportHandler: nil,
            analyticsHandler: analyticsHandler
        )
    }

    private func makeOldFlow(showsIntro: Bool = false) -> UserCodeFlow {
        UserCodeFlow(usesNewFlow: false, showsResetCodesIntro: showsIntro, supportHandler: nil, analyticsHandler: nil)
    }

    private func makeRequest(flow: UserCodeFlow) -> UserCodeRequest {
        UserCodeRequest(type: .accessCode, userCodeFlow: flow) { _ in }
    }
}

private final class RecordingResetCodesViewDelegate: ResetCodesViewDelegate {
    private(set) var states: [ResetCodesViewState] = []

    func setState(_ state: ResetCodesViewState) {
        states.append(state)
    }

    func showError(_ error: TangemSdkError) {}

    private(set) var alerts: [Alert] = []

    func showAlert(_ title: String, message: String, buttonTitle: String, onContinue: @escaping () -> Void) {
        alerts.append(Alert(title: title, message: message, buttonTitle: buttonTitle, onContinue: onContinue))
    }

    struct Alert {
        let title: String
        let message: String
        let buttonTitle: String
        let onContinue: () -> Void
    }

    func hide(completion: (() -> Void)?) {
        completion?()
    }
}

private final class AccessCodeStoreSpy: SystemPasswordSavingFactory {
    private let state = OSAllocatedUnfairLock(initialState: [SavedCode]())

    var saved: [SavedCode] {
        state.withLock { $0 }
    }

    func make(domain: String) -> any SystemPasswordSaving {
        Store(domain: domain, state: state)
    }

    struct SavedCode: Equatable {
        let user: String
        let password: String
        let domain: String
    }

    private struct Store: SystemPasswordSaving {
        let domain: String
        let state: OSAllocatedUnfairLock<[SavedCode]>

        func save(_ credential: some SystemPasswordCredential) async throws {
            let code = SavedCode(user: credential.user, password: credential.password, domain: domain)
            state.withLock { $0.append(code) }
        }
    }
}

private final class ScriptedResetPinService: ResetPinService {
    let states = CurrentValueSubject<ResetPinService.State, Never>(.needCode)
    let errors = CurrentValueSubject<TangemSdkError?, Never>(nil)
    var scriptedResetPinCard: ResetPinCard?

    override var resetPinCard: ResetPinCard? {
        scriptedResetPinCard
    }

    override var currentState: ResetPinService.State {
        states.value
    }

    override var currentStatePublisher: AnyPublisher<ResetPinService.State, Never> {
        states.eraseToAnyPublisher()
    }

    override var errorPublisher: AnyPublisher<TangemSdkError?, Never> {
        errors.eraseToAnyPublisher()
    }

    init() {
        super.init(config: Config())
    }
}

private final class ForwardingResetCodesViewDelegate: ResetCodesViewDelegate {
    var base: ResetCodesViewDelegate?
    private(set) var states: [ResetCodesViewState] = []

    init(base: ResetCodesViewDelegate) {
        self.base = base
    }

    func setState(_ state: ResetCodesViewState) {
        states.append(state)
        base?.setState(state)
    }

    func showError(_ error: TangemSdkError) {
        base?.showError(error)
    }

    func showAlert(_ title: String, message: String, buttonTitle: String, onContinue: @escaping () -> Void) {
        base?.showAlert(title, message: message, buttonTitle: buttonTitle, onContinue: onContinue)
    }

    func hide(completion: (() -> Void)?) {
        base?.hide(completion: completion)
    }
}

private final class DeinitLogger: TangemSdkLogger, @unchecked Sendable {
    let deinitsLogged = XCTestExpectation(description: "Deinits logged")

    private let lock = NSLock()
    private var pending: Set<String>

    init(expected: Set<String>) {
        pending = expected
    }

    func log(_ message: String, level: Log.Level) {
        lock.lock()
        defer { lock.unlock() }

        guard pending.remove(message) != nil, pending.isEmpty else { return }

        deinitsLogged.fulfill()
    }
}
