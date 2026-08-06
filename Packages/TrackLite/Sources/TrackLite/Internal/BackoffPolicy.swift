//
//  BackoffPolicy.swift
//  TrackLite
//
//  Created by BitFuse on 06/08/2026.
//

import Foundation

extension Duration {
    /// The duration expressed as seconds, for date arithmetic.
    var timeInterval: TimeInterval {
        let parts = components
        return Double(parts.seconds) + Double(parts.attoseconds) / 1e18
    }
}

/// Pure, value-type description of the exponential-backoff retry schedule.
///
/// A failed event's next attempt is due `delay(forRetryCount:)` after its last
/// attempt: 1 → 1 min, 2 → 2 min, 3 → 4 min, 4 → 8 min … doubling each time.
/// Once `retryCount` reaches `maxRetryCount` the event is no longer retried
/// (it becomes a durable, dead-lettered `failed` record).
struct BackoffPolicy: Sendable, Equatable {

    /// Delay before the first retry; each subsequent retry doubles it.
    var base: Duration = .seconds(60)

    /// Retries stop once an event's `retryCount` reaches this value.
    var maxRetryCount: Int = 5

    /// Backoff delay after `retryCount` failed attempts.
    func delay(forRetryCount retryCount: Int) -> Duration {
        guard retryCount > 0 else { return .zero }
        // Cap the exponent so the shift can never overflow.
        let exponent = min(retryCount - 1, 16)
        return base * Double(1 << exponent)
    }

    /// Whether an event with the given retry count is still eligible to retry.
    func shouldRetry(retryCount: Int) -> Bool {
        retryCount < maxRetryCount
    }

    /// Whether a failed event is due for another attempt at `now`.
    func isDue(retryCount: Int, lastAttemptAt: Date?, now: Date) -> Bool {
        guard shouldRetry(retryCount: retryCount) else { return false }
        let last = lastAttemptAt ?? .distantPast
        let readyAt = last.addingTimeInterval(delay(forRetryCount: retryCount).timeInterval)
        return now >= readyAt
    }
}
