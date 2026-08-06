//
//  BackoffPolicyTests.swift
//  TrackLite
//
//  Created by BitFuse on 06/08/2026.
//

import Foundation
import Testing
@testable import TrackLite

@Suite("BackoffPolicy")
struct BackoffPolicyTests {

    private let policy = BackoffPolicy(base: .seconds(60), maxRetryCount: 5)

    @Test("delays double: 1, 2, 4, 8 minutes")
    func exponentialSchedule() {
        #expect(policy.delay(forRetryCount: 1) == .seconds(60))
        #expect(policy.delay(forRetryCount: 2) == .seconds(120))
        #expect(policy.delay(forRetryCount: 3) == .seconds(240))
        #expect(policy.delay(forRetryCount: 4) == .seconds(480))
    }

    @Test("a zero retry count has no delay")
    func zeroRetryNoDelay() {
        #expect(policy.delay(forRetryCount: 0) == .zero)
    }

    @Test("shouldRetry stops at the max retry count")
    func stopsAtMax() {
        #expect(policy.shouldRetry(retryCount: 4))
        #expect(!policy.shouldRetry(retryCount: 5))
        #expect(!policy.shouldRetry(retryCount: 6))
    }

    @Test("large retry counts do not overflow")
    func noOverflow() {
        // Exponent is capped; this must simply not crash and stay positive.
        #expect(policy.delay(forRetryCount: 1000) > .zero)
    }

    @Test("isDue is false before the backoff elapses")
    func notDueBeforeBackoff() {
        let now = Date(timeIntervalSince1970: 10_000)
        // Failed 30s ago; retryCount 1 needs 60s.
        let last = now.addingTimeInterval(-30)
        #expect(!policy.isDue(retryCount: 1, lastAttemptAt: last, now: now))
    }

    @Test("isDue is true once the backoff has elapsed")
    func dueAfterBackoff() {
        let now = Date(timeIntervalSince1970: 10_000)
        let last = now.addingTimeInterval(-120) // 2 min ago; retryCount 1 needs 60s
        #expect(policy.isDue(retryCount: 1, lastAttemptAt: last, now: now))
    }

    @Test("isDue is false once retries are exhausted, however old")
    func notDueWhenExhausted() {
        let now = Date(timeIntervalSince1970: 10_000)
        let ancient = Date(timeIntervalSince1970: 0)
        #expect(!policy.isDue(retryCount: 5, lastAttemptAt: ancient, now: now))
    }
}
