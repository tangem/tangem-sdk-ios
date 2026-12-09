//
//  SystemPasswordManagerService.swift
//  TangemSdk
//
//  Created by [REDACTED_AUTHOR]
//  Copyright © 2026 Tangem AG. All rights reserved.
//

import AuthenticationServices
import Foundation
import Security
import UIKit

final class SystemPasswordManagerService: Sendable {
    private let domain: String

    init(domain: String) {
        self.domain = domain
    }
}

// MARK: - Internal

extension SystemPasswordManagerService {
    func save(
        _ credential: some SystemPasswordCredential,
        anchor: UIWindow? = nil
    ) async throws(SystemPasswordManagerError) {
        do {
            try await performSave(credential: credential, anchor: anchor)
        } catch let error as SystemPasswordManagerError {
            throw error
        } catch {
            let nsError = error as NSError
            throw SystemPasswordManagerError.saveFailed(domain: nsError.domain, code: nsError.code)
        }
    }
}

// MARK: - Private

private extension SystemPasswordManagerService {
    func performSave(credential: some SystemPasswordCredential, anchor: UIWindow?) async throws {
        if #available(iOS 26.2, *) {
            try await saveToCredentialManager(credential: credential, anchor: anchor)
        } else {
            try await addSharedWebCredential(credential: credential)
        }
    }

    @available(iOS 26.2, *)
    @MainActor
    func saveToCredentialManager(credential: some SystemPasswordCredential, anchor: UIWindow?) async throws {
        guard let anchor = anchor ?? UIApplication.shared.foregroundKeyWindow else {
            throw SystemPasswordManagerError.anchorNotFound
        }

        let scope = ASAutoFillURLScope(host: domain)
        let passwordCredential = ASPasswordCredential(user: credential.user, password: credential.password)

        do {
            try await ASCredentialDataManager().save(password: passwordCredential, for: scope, anchor: anchor)
        } catch let error as ASAuthorizationError where error.code == .canceled {
            return
        }
    }

    @available(iOS, deprecated: 100000.0, message: "Legacy path, replaced by ASCredentialDataManager on iOS 26.2+")
    func addSharedWebCredential(credential: some SystemPasswordCredential) async throws {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, any Error>) in
            SecAddSharedWebCredential(
                domain as CFString,
                credential.user as CFString,
                credential.password as CFString
            ) { error in
                if let error {
                    continuation.resume(throwing: error)
                } else {
                    continuation.resume()
                }
            }
        }
    }
}
