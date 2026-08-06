//
//  UploadManagerTests.swift
//  TrackLite
//
//  Created by BitFuse on 06/08/2026.
//

import Foundation
import SwiftData
import Testing
@testable import TrackLite

@Suite("UploadManager pipeline")
struct UploadManagerTests {

    private func makeStore() throws -> EventStore {
        EventStore(modelContainer: try ModelContainer.trackLite(inMemory: true))
    }

    private func seed(_ store: EventStore, count: Int) async throws {
        for i in 0..<count {
            try await store.save(
                TrackLiteEvent(name: "e\(i)", timestamp: Date(timeIntervalSince1970: Double(i)))
            )
        }
    }

    @Test("100 pending events upload as five batches of 20")
    func batchingSplitsCorrectly() async throws {
        let store = try makeStore()
        try await seed(store, count: 100)
        let service = RecordingAnalyticsService()
        let manager = UploadManager(repository: store, service: service, batchSize: 20, policy: BackoffPolicy(), debugMode: false)

        let outcome = await manager.upload()

        #expect(await service.uploadCallCount == 5)
        #expect(await service.batchSizes == [20, 20, 20, 20, 20])
        #expect(outcome.batchCount == 5)
        #expect(outcome.sent == 100)
    }

    @Test("a partial final batch is uploaded")
    func batchingHandlesRemainder() async throws {
        let store = try makeStore()
        try await seed(store, count: 45)
        let service = RecordingAnalyticsService()
        let manager = UploadManager(repository: store, service: service, batchSize: 20, policy: BackoffPolicy(), debugMode: false)

        _ = await manager.upload()

        #expect(await service.batchSizes == [20, 20, 5])
    }

    @Test("success marks every event sent and empties pending")
    func successMarksSent() async throws {
        let store = try makeStore()
        try await seed(store, count: 30)
        let manager = UploadManager(
            repository: store,
            service: RecordingAnalyticsService(),
            batchSize: 20,
            policy: BackoffPolicy(),
            debugMode: false
        )

        let outcome = await manager.upload()
        let counts = try await store.counts()

        #expect(outcome.sent == 30)
        #expect(outcome.failed == 0)
        #expect(counts[.sent] == 30)
        #expect(counts[.pending] == 0)
        #expect(counts[.sending] == 0)
    }

    @Test("failure marks events failed and increments retry count")
    func failureMarksFailedAndRetries() async throws {
        let store = try makeStore()
        try await seed(store, count: 25)
        let manager = UploadManager(
            repository: store,
            service: RecordingAnalyticsService(shouldFail: true),
            batchSize: 20,
            policy: BackoffPolicy(),
            debugMode: false
        )

        let outcome = await manager.upload()
        let counts = try await store.counts()
        let stored = try await store.allStored()

        #expect(outcome.failed == 25)
        #expect(outcome.sent == 0)
        #expect(counts[.failed] == 25)
        #expect(counts[.pending] == 0)
        #expect(stored.allSatisfy { $0.retryCount == 1 })
    }

    @Test("events are marked sending while the upload is in flight")
    func sendingTransitionObserved() async throws {
        let store = try makeStore()
        try await seed(store, count: 100)
        let service = RecordingAnalyticsService(observing: store)
        let manager = UploadManager(repository: store, service: service, batchSize: 20, policy: BackoffPolicy(), debugMode: false)

        _ = await manager.upload()

        // Each batch is marked `sending` before its upload runs; only the
        // in-flight batch is `sending` at a time, so the max observed is 20.
        #expect(await service.maxSendingDuringUpload == 20)
        #expect(try await store.counts()[.sent] == 100)
    }

    @Test("an empty queue does not call the service")
    func emptyQueueIsNoOp() async throws {
        let store = try makeStore()
        let service = RecordingAnalyticsService()
        let manager = UploadManager(repository: store, service: service, batchSize: 20, policy: BackoffPolicy(), debugMode: false)

        let outcome = await manager.upload()

        #expect(outcome == UploadOutcome())
        #expect(await service.uploadCallCount == 0)
    }

    @Test("concurrent upload runs are coalesced — each event uploads once")
    func concurrentRunsCoalesce() async throws {
        let store = try makeStore()
        try await seed(store, count: 60)
        // A delay opens a reentrancy window during the network call.
        let service = RecordingAnalyticsService(delay: .milliseconds(50))
        let manager = UploadManager(repository: store, service: service, batchSize: 20, policy: BackoffPolicy(), debugMode: false)

        async let first = manager.upload()
        async let second = manager.upload()
        let outcomes = await [first, second]

        // Exactly one run did the work; the other was coalesced.
        #expect(outcomes.filter(\.skipped).count == 1)
        #expect(await service.totalReceived == 60)     // no double upload
        #expect(try await store.counts()[.sent] == 60)
    }
}
