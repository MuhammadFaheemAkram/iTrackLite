//
//  RetryTests.swift
//  TrackLite
//
//  Created by BitFuse on 06/08/2026.
//

import Foundation
import SwiftData
import Testing
@testable import TrackLite

@Suite("Retry engine (UploadManager)")
struct RetryTests {

    private func makeStore() throws -> EventStore {
        EventStore(modelContainer: try ModelContainer.trackLite(inMemory: true))
    }

    private func makeManager(
        store: EventStore,
        service: any AnalyticsService,
        policy: BackoffPolicy = BackoffPolicy(base: .seconds(60), maxRetryCount: 5)
    ) -> UploadManager {
        UploadManager(repository: store, service: service, batchSize: 20, policy: policy, debugMode: false)
    }

    @Test("markFailed records failure, retry count, and attempt time")
    func markFailedBookkeeping() async throws {
        let store = try makeStore()
        let event = TrackLiteEvent(name: "x")
        try await store.save(event)

        let when = Date(timeIntervalSince1970: 5_000)
        try await store.markFailed([event.id], attemptedAt: when)

        let snapshot = try #require(try await store.allStored().first)
        #expect(snapshot.status == .failed)
        #expect(snapshot.retryCount == 1)
        #expect(snapshot.lastAttemptAt == when)
    }

    @Test("a failed event whose backoff has elapsed is retried and sent")
    func dueFailureIsRetried() async throws {
        let store = try makeStore()
        let event = TrackLiteEvent(name: "x")
        try await store.save(event)
        // Failed an hour ago → well past the 1-minute first backoff.
        try await store.markFailed([event.id], attemptedAt: Date(timeIntervalSinceNow: -3_600))

        let outcome = await makeManager(store: store, service: RecordingAnalyticsService()).upload()

        #expect(outcome.sent == 1)
        #expect(try await store.counts()[.sent] == 1)
        #expect(try await store.counts()[.failed] == 0)
    }

    @Test("a recently failed event is not retried yet")
    func freshFailureIsNotRetried() async throws {
        let store = try makeStore()
        let event = TrackLiteEvent(name: "x")
        try await store.save(event)
        try await store.markFailed([event.id], attemptedAt: Date()) // just now

        let service = RecordingAnalyticsService()
        let outcome = await makeManager(store: store, service: service).upload()

        #expect(outcome == UploadOutcome())          // nothing uploaded
        #expect(await service.uploadCallCount == 0)
        #expect(try await store.counts()[.failed] == 1)
    }

    @Test("an event that exhausted its retries stays failed")
    func exhaustedRetriesStayFailed() async throws {
        let store = try makeStore()
        let event = TrackLiteEvent(name: "x")
        try await store.save(event)
        // Drive retryCount to the max (5) with an ancient attempt time.
        for _ in 0..<5 {
            try await store.markFailed([event.id], attemptedAt: Date(timeIntervalSince1970: 0))
        }

        let service = RecordingAnalyticsService()
        _ = await makeManager(store: store, service: service).upload()

        #expect(await service.uploadCallCount == 0)   // not requeued
        let snapshot = try #require(try await store.allStored().first)
        #expect(snapshot.status == .failed)
        #expect(snapshot.retryCount == 5)
    }

    @Test("a repeated failure lengthens backoff and re-marks failed")
    func repeatedFailureIncrementsRetry() async throws {
        let store = try makeStore()
        let event = TrackLiteEvent(name: "x")
        try await store.save(event)
        try await store.markFailed([event.id], attemptedAt: Date(timeIntervalSinceNow: -3_600))

        // Service fails, so the requeued event fails again.
        _ = await makeManager(store: store, service: RecordingAnalyticsService(shouldFail: true)).upload()

        let snapshot = try #require(try await store.allStored().first)
        #expect(snapshot.status == .failed)
        #expect(snapshot.retryCount == 2)             // 1 (setup) → 2 (this run)
        #expect(snapshot.lastAttemptAt ?? .distantPast > Date(timeIntervalSinceNow: -60))
    }
}
