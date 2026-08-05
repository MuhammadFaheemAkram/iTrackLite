//
//  RecordingAnalyticsService.swift
//  TrackLite
//
//  Created by BitFuse on 06/08/2026.
//

import Foundation
@testable import TrackLite

/// Deterministic `AnalyticsService` test double.
///
/// Records the batches it receives, can be forced to succeed or fail, can add a
/// delay to open a reentrancy window, and can peek at a store mid-upload to
/// verify the `sending` transition.
actor RecordingAnalyticsService: AnalyticsService {

    private let shouldFail: Bool
    private let delay: Duration
    private let observedStore: EventStore?

    private(set) var receivedBatches: [[EventDTO]] = []
    private(set) var maxSendingDuringUpload = 0

    init(
        shouldFail: Bool = false,
        delay: Duration = .zero,
        observing observedStore: EventStore? = nil
    ) {
        self.shouldFail = shouldFail
        self.delay = delay
        self.observedStore = observedStore
    }

    func upload(_ events: [EventDTO]) async throws -> UploadResponse {
        receivedBatches.append(events)

        if let observedStore {
            let counts = try await observedStore.counts()
            maxSendingDuringUpload = max(maxSendingDuringUpload, counts[.sending] ?? 0)
        }

        if delay > .zero {
            try? await Task.sleep(for: delay)
        }

        if shouldFail {
            throw AnalyticsError.serverUnavailable
        }
        return UploadResponse(receivedCount: events.count)
    }

    // MARK: - Assertions helpers

    var uploadCallCount: Int { receivedBatches.count }
    var batchSizes: [Int] { receivedBatches.map(\.count) }
    var totalReceived: Int { receivedBatches.reduce(0) { $0 + $1.count } }
}
