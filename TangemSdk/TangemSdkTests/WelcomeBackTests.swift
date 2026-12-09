//
//  WelcomeBackTests.swift
//  TangemSdkTests
//
//  Created by [REDACTED_AUTHOR]
//  Copyright © 2026 Tangem AG. All rights reserved.
//

import Foundation
import XCTest
@testable import TangemSdk

@MainActor
final class WelcomeBackTests: XCTestCase {
    func testNewFlowLogsEveryButtonAndCompletes() {
        let handler = UserCodeHandlerMock()
        var results: [Bool] = []
        let sut = makeView(usesNewFlow: true, handler: handler) { results.append((try? $0.get()) ?? false) }

        sut.confirm()
        sut.newWallet()
        sut.close()

        XCTAssertEqual(handler.events, [
            .buttonTapped(.continue, screen: .alreadyActivated),
            .buttonTapped(.newWallet, screen: .alreadyActivated),
            .buttonTapped(.close, screen: .alreadyActivated),
        ])
        XCTAssertEqual(results, [true, false])
    }

    func testOldFlowAlsoHandsEveryButtonToTheHandlerAndCompletes() {
        let handler = UserCodeHandlerMock()
        var results: [Bool] = []
        let sut = makeView(usesNewFlow: false, handler: handler) { results.append((try? $0.get()) ?? false) }

        sut.confirm()
        sut.newWallet()
        sut.close()

        XCTAssertEqual(handler.events, [
            .buttonTapped(.continue, screen: .alreadyActivated),
            .buttonTapped(.newWallet, screen: .alreadyActivated),
            .buttonTapped(.close, screen: .alreadyActivated),
        ])
        XCTAssertEqual(results, [true, false])
    }

    private func makeView(
        usesNewFlow: Bool,
        handler: UserCodeHandlerMock,
        completion: @escaping CompletionResult<Bool>
    ) -> WelcomeBackView {
        WelcomeBackView(
            userCodeFlow: UserCodeFlow(usesNewFlow: usesNewFlow, showsResetCodesIntro: false, supportHandler: handler, analyticsHandler: handler),
            completion: completion
        )
    }
}
