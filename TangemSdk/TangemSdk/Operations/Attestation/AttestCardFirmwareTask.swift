//
//  AttestCardFirmwareTask.swift
//  TangemSdk
//
//  Created by [REDACTED_AUTHOR]
//  Copyright © 2026 Tangem AG. All rights reserved.
//

import Foundation

public final class AttestCardFirmwareTask: CardSessionRunnable {
    public var preflightReadMode: PreflightReadMode { .readCardOnly }

    private let requests: [Request]

    public init(requests: [Request]) {
        self.requests = requests
    }

    deinit {
        Log.debug("AttestCardFirmwareTask deinit")
    }

    public func run(in session: CardSession, completion: @escaping CompletionResult<[AttestCardFirmwareResponse]>) {
        attest(requestIndex: 0, responses: [], session, completion)
    }

    private func attest(
        requestIndex: Int,
        responses: [AttestCardFirmwareResponse],
        _ session: CardSession,
        _ completion: @escaping CompletionResult<[AttestCardFirmwareResponse]>
    ) {
        if requestIndex == requests.count {
            completion(.success(responses))
            return
        }

        let request = requests[requestIndex]
        let command = AttestCardFirmwareCommand(
            codePageAddress: request.codePageAddress,
            codePageCount: request.codePageCount,
            challenge: request.challenge
        )

        command.run(in: session) { result in
            switch result {
            case .success(let response):
                self.attest(
                    requestIndex: requestIndex + 1,
                    responses: responses + [response],
                    session,
                    completion
                )
            case .failure(let error):
                completion(.failure(error))
            }

            withExtendedLifetime(command) {}
        }
    }
}

public extension AttestCardFirmwareTask {
    struct Request {
        public let codePageAddress: Int
        public let codePageCount: Int
        public let challenge: Data?

        public init(codePageAddress: Int, codePageCount: Int, challenge: Data? = nil) {
            self.codePageAddress = codePageAddress
            self.codePageCount = codePageCount
            self.challenge = challenge
        }
    }
}
