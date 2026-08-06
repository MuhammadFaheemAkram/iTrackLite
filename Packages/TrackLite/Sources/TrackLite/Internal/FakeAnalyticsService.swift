//
//  FakeAnalyticsService.swift
//  TrackLite
//
//  Created by BitFuse on 06/08/2026.
//

import Foundation

/// A stand-in analytics backend that simulates network latency and random
/// failures, so the full pipeline (batching, status transitions, retry) can be
/// exercised entirely offline.
///
/// It is an `actor` so the debug dashboard can adjust `failureRate` at runtime
/// (a demo control) without data races. A real implementation backed by
/// `URLSession` would conform to the same `AnalyticsService` protocol.
actor FakeAnalyticsService: AnalyticsService {

    /// Probability in `0...1` that any given batch upload fails.
    /// `0` never fails, `1` always fails — handy for deterministic tests and demos.
    private var failureRate: Double

    /// Simulated round-trip latency per upload.
    private let latency: Duration

    private let debugMode: Bool

    init(failureRate: Double = 0.1, latency: Duration = .milliseconds(300), debugMode: Bool = false) {
        self.failureRate = min(max(failureRate, 0), 1)
        self.latency = latency
        self.debugMode = debugMode
    }

    /// Adjusts the simulated failure rate (debug/demo control).
    func setFailureRate(_ rate: Double) {
        failureRate = min(max(rate, 0), 1)
        TrackLiteLog.debug("failure rate set to \(failureRate)", enabled: debugMode)
    }

    func upload(_ events: [EventDTO]) async throws -> UploadResponse {
        if latency > .zero {
            try? await Task.sleep(for: latency)
        }

        if Double.random(in: 0..<1) < failureRate {
            TrackLiteLog.debug("fake server rejected batch of \(events.count)", enabled: debugMode)
            throw AnalyticsError.serverUnavailable
        }

        TrackLiteLog.debug("fake server accepted batch of \(events.count)", enabled: debugMode)
        return UploadResponse(receivedCount: events.count)
    }
}
