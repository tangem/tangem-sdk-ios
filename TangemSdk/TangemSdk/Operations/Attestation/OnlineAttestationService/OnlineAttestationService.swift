//
//  OnlineAttestationService.swift
//  TangemSdk
//
//  Created by [REDACTED_AUTHOR]
//  Copyright © 2025 Tangem AG. All rights reserved.
//

import Foundation

protocol OnlineAttestationService {
    func attestCard() async throws -> OnlineAttestationResponse
}

extension OnlineAttestationService {
    func attestCard(timeout: Duration?) async throws -> OnlineAttestationResponse {
        guard let timeout else {
            return try await attestCard()
        }

        do {
            return try await Task.run(withTimeout: timeout) {
                try await self.attestCard()
            }
        } catch is TaskTimeoutError {
            // Existing error handling expects only `URLError` here
            throw NetworkServiceError.urlSessionError(URLError(.timedOut))
        } catch is CancellationError {
            // Existing error handling expects only `URLError` here
            throw NetworkServiceError.urlSessionError(URLError(.cancelled))
        }
    }
}
