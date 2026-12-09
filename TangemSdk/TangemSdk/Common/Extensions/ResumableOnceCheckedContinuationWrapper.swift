//
//  ResumableOnceCheckedContinuationWrapper.swift
//  TangemSdk
//
//  Created by [REDACTED_AUTHOR]
//  Copyright © 2026 Tangem AG. All rights reserved.
//

import Foundation
import os.lock

/// Mirrors `ResumableOnceCheckedContinuationWrapper` from the Tangem app's `TangemFoundation` module.
/// Resumes the given checked continuation exactly once.
/// - Note: This wrapper uses internal synchronization, so it marked with `[REDACTED_USERNAME] Sendable`.
final class ResumableOnceCheckedContinuationWrapper<T, E>: @unchecked Sendable where E: Error {
    private let innerContinuation: CheckedContinuation<T, E>
    private let criticalSection = OSAllocatedUnfairLock()
    private var isResumed = false

    init(_ innerContinuation: CheckedContinuation<T, E>) {
        self.innerContinuation = innerContinuation
    }

    /// Safe shim for `CheckedContinuation.resume(returning:)`.
    func resumeIfNeeded(returning value: T) {
        resumeIfNeeded(with: .success(value))
    }

    /// Safe shim for `CheckedContinuation.resume(throwing:)`.
    func resumeIfNeeded(throwing error: E) {
        resumeIfNeeded(with: .failure(error))
    }

    @discardableResult
    func resumeIfNeeded(with result: Result<T, E>) -> Bool {
        let continuationToResume: CheckedContinuation<T, E>? = criticalSection.withLockUnchecked { _ in
            if isResumed {
                return nil
            }

            isResumed = true
            return innerContinuation
        }

        // Resuming should be performed outside of critical section to avoid potential deadlocks
        continuationToResume?.resume(with: result)

        return continuationToResume != nil
    }
}

// MARK: - Convenience extensions

extension ResumableOnceCheckedContinuationWrapper where T == Void {
    func resumeIfNeeded() {
        resumeIfNeeded(returning: ())
    }
}
