//
//  ResetCodesFlowTests.swift
//  TangemSdkTests
//
//  Created by [REDACTED_AUTHOR]
//  Copyright © 2026 Tangem AG. All rights reserved.
//

import Foundation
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
                userCodeFlow: flow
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
            userCodeFlow: makeNewFlow()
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
        wait(for: [released], timeout: 2)
    }

    private func makeDefaultViewDelegate() -> DefaultResetCodesViewDelegate {
        let viewDelegate = DefaultViewDelegateFactory(style: TangemSdkStyle()).makeResetCodesViewDelegate()
        return viewDelegate as! DefaultResetCodesViewDelegate
    }

    private func makeNewFlow() -> UserCodeFlow {
        UserCodeFlow(usesNewFlow: true, supportHandler: nil, analyticsHandler: nil)
    }

    private func makeOldFlow() -> UserCodeFlow {
        UserCodeFlow(usesNewFlow: false, supportHandler: nil, analyticsHandler: nil)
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

    func showAlert(_ title: String, message: String, onContinue: @escaping () -> Void) {}

    func hide(completion: (() -> Void)?) {}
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

    func showAlert(_ title: String, message: String, onContinue: @escaping () -> Void) {
        base?.showAlert(title, message: message, onContinue: onContinue)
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
