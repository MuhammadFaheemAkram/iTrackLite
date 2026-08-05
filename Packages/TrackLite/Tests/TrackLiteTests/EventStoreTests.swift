//
//  EventStoreTests.swift
//  TrackLite
//
//  Created by BitFuse on 06/08/2026.
//

import Foundation
import SwiftData
import Testing
@testable import TrackLite

@Suite("EventStore (SwiftData)")
struct EventStoreTests {

    /// Fresh in-memory store per test — nothing touches disk.
    private func makeStore() throws -> EventStore {
        let container = try ModelContainer.trackLite(inMemory: true)
        return EventStore(modelContainer: container)
    }

    @Test("save persists an event as pending")
    func saveInsertsPending() async throws {
        let store = try makeStore()
        try await store.save(TrackLiteEvent(name: "screen_opened"))

        let pending = try await store.pending(limit: .max)
        let counts = try await store.counts()

        #expect(pending.count == 1)
        #expect(pending.first?.name == "screen_opened")
        #expect(counts[.pending] == 1)
    }

    @Test("pending returns only pending events, oldest first")
    func pendingFiltersAndOrders() async throws {
        let store = try makeStore()
        let older = TrackLiteEvent(name: "first", timestamp: Date(timeIntervalSince1970: 100))
        let newer = TrackLiteEvent(name: "second", timestamp: Date(timeIntervalSince1970: 200))
        try await store.save(older)
        try await store.save(newer)

        // Move the older one out of pending.
        try await store.mark([older.id], as: .sent)

        let pending = try await store.pending(limit: .max)
        #expect(pending.map(\.name) == ["second"])
    }

    @Test("pending honors the fetch limit")
    func pendingRespectsLimit() async throws {
        let store = try makeStore()
        for i in 0..<5 {
            try await store.save(TrackLiteEvent(name: "e\(i)", timestamp: Date(timeIntervalSince1970: Double(i))))
        }
        let limited = try await store.pending(limit: 3)
        #expect(limited.count == 3)
        #expect(limited.map(\.name) == ["e0", "e1", "e2"])
    }

    @Test("mark moves events between statuses")
    func markUpdatesStatus() async throws {
        let store = try makeStore()
        let event = TrackLiteEvent(name: "x")
        try await store.save(event)

        try await store.mark([event.id], as: .sending)
        #expect(try await store.counts()[.sending] == 1)

        try await store.mark([event.id], as: .sent)
        let counts = try await store.counts()
        #expect(counts[.sent] == 1)
        #expect(counts[.pending] == 0)
        #expect(counts[.sending] == 0)
    }

    @Test("incrementRetry raises the retry count and marks failed")
    func incrementRetryAndFail() async throws {
        let store = try makeStore()
        let event = TrackLiteEvent(name: "x")
        try await store.save(event)

        try await store.mark([event.id], as: .failed)
        try await store.incrementRetry([event.id])
        try await store.incrementRetry([event.id])

        let snapshot = try await store.allStored().first
        #expect(snapshot?.status == .failed)
        #expect(snapshot?.retryCount == 2)
    }

    @Test("counts covers every status")
    func countsAllStatuses() async throws {
        let store = try makeStore()
        let a = TrackLiteEvent(name: "a")
        let b = TrackLiteEvent(name: "b")
        let c = TrackLiteEvent(name: "c")
        try await store.save(a)
        try await store.save(b)
        try await store.save(c)
        try await store.mark([a.id], as: .sent)
        try await store.mark([b.id], as: .failed)

        let counts = try await store.counts()
        #expect(counts[.pending] == 1)
        #expect(counts[.sent] == 1)
        #expect(counts[.failed] == 1)
        #expect(counts[.sending] == 0)
    }

    @Test("deleteAll empties the queue")
    func deleteAllClears() async throws {
        let store = try makeStore()
        try await store.save(TrackLiteEvent(name: "x"))
        try await store.deleteAll()
        #expect(try await store.allStored().isEmpty)
    }

    @Test("mark and incrementRetry are no-ops for empty id lists")
    func emptyIdListsAreNoOps() async throws {
        let store = try makeStore()
        try await store.save(TrackLiteEvent(name: "x"))
        try await store.mark([], as: .sent)
        try await store.incrementRetry([])
        #expect(try await store.counts()[.pending] == 1)
    }
}
