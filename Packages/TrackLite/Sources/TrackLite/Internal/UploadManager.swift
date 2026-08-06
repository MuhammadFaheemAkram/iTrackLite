//
//  UploadManager.swift
//  TrackLite
//
//  Created by BitFuse on 06/08/2026.
//

import Foundation

/// Result of a single upload run, surfaced for logging, the dashboard, and tests.
struct UploadOutcome: Sendable, Equatable {
    var batchCount = 0
    var sent = 0
    var failed = 0
    /// `true` when the run was coalesced because another run was in progress.
    var skipped = false
}

/// Drives one pass of the analytics pipeline: read pending events, split them
/// into batches, and move each batch `pending → sending → sent/failed`.
///
/// It is an `actor`, and it guards against overlapping runs with `isUploading`.
/// That flag matters because of **actor reentrancy**: while one run is suspended
/// awaiting the network, a second `upload()` could otherwise start and re-read
/// the queue. The guard is set synchronously before the first `await`, so a
/// concurrent run is coalesced instead of double-uploading events.
actor UploadManager {

    private let repository: any EventRepository
    private let service: any AnalyticsService
    private let batchSize: Int
    private let policy: BackoffPolicy
    private let debugMode: Bool

    private var isUploading = false

    init(
        repository: any EventRepository,
        service: any AnalyticsService,
        batchSize: Int,
        policy: BackoffPolicy,
        debugMode: Bool
    ) {
        self.repository = repository
        self.service = service
        self.batchSize = batchSize
        self.policy = policy
        self.debugMode = debugMode
    }

    /// Uploads all currently pending events in batches. Safe to call
    /// concurrently — overlapping calls are coalesced.
    @discardableResult
    func upload() async -> UploadOutcome {
        guard !isUploading else {
            TrackLiteLog.debug("upload skipped — already in progress", enabled: debugMode)
            return UploadOutcome(skipped: true)
        }
        isUploading = true
        defer { isUploading = false }

        let now = Date()
        // Move any failed events whose backoff has elapsed back to pending so
        // this same run retries them.
        await requeueDueFailures(now: now)

        let pending = (try? await repository.pending(limit: .max)) ?? []
        guard !pending.isEmpty else {
            TrackLiteLog.debug("upload: nothing pending", enabled: debugMode)
            return UploadOutcome()
        }

        let batches = pending.chunked(into: batchSize)
        TrackLiteLog.debug(
            "uploading \(pending.count) events in \(batches.count) batch(es) of \(batchSize)",
            enabled: debugMode
        )

        var outcome = UploadOutcome(batchCount: batches.count)
        for batch in batches {
            outcome = await send(batch, at: now, into: outcome)
        }
        return outcome
    }

    // MARK: - Retry requeue

    /// Moves `failed` events that are due (backoff elapsed, retries remaining)
    /// back to `pending`. Events that have exhausted their retries stay
    /// `failed` as a durable dead-letter record.
    private func requeueDueFailures(now: Date) async {
        let failed = (try? await repository.failedEvents()) ?? []
        let due = failed
            .filter { policy.isDue(retryCount: $0.retryCount, lastAttemptAt: $0.lastAttemptAt, now: now) }
            .map(\.id)

        guard !due.isEmpty else { return }
        try? await repository.mark(due, as: .pending)
        TrackLiteLog.debug("requeued \(due.count) failed event(s) for retry", enabled: debugMode)
    }

    // MARK: - Single batch

    private func send(_ batch: [TrackLiteEvent], at now: Date, into outcome: UploadOutcome) async -> UploadOutcome {
        var outcome = outcome
        let ids = batch.map(\.id)

        // pending → sending, persisted before the network call.
        try? await repository.mark(ids, as: .sending)

        do {
            _ = try await service.upload(batch.map(EventMapper.dto(from:)))
            try? await repository.mark(ids, as: .sent)              // sending → sent
            outcome.sent += ids.count
            TrackLiteLog.debug("batch of \(ids.count) accepted [sent]", enabled: debugMode)
        } catch {
            // sending → failed, retry counter incremented, attempt time recorded.
            try? await repository.markFailed(ids, attemptedAt: now)
            outcome.failed += ids.count
            TrackLiteLog.debug("batch of \(ids.count) failed [failed]: \(error)", enabled: debugMode)
        }
        return outcome
    }
}
