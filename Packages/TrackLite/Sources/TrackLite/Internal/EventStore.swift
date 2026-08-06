//
//  EventStore.swift
//  TrackLite
//
//  Created by BitFuse on 06/08/2026.
//

import Foundation
import SwiftData

/// Actor-isolated, SwiftData-backed event queue — the concrete
/// `EventRepository`.
///
/// `@ModelActor` gives the store its own `ModelContext` bound to the actor's
/// executor, so every read and write happens on the actor. That is what makes
/// concurrent `track` calls from many tasks safe: SwiftData is only ever
/// touched from one isolation domain.
@ModelActor
actor EventStore: EventRepository {

    func save(_ event: TrackLiteEvent) throws {
        modelContext.insert(EventMapper.entity(from: event))
        try modelContext.save()
    }

    func pending(limit: Int) throws -> [TrackLiteEvent] {
        let pendingRaw = EventStatus.pending.rawValue
        var descriptor = FetchDescriptor<EventEntity>(
            predicate: #Predicate { $0.statusRaw == pendingRaw },
            sortBy: [SortDescriptor(\.timestamp, order: .forward)]
        )
        if limit != .max {
            descriptor.fetchLimit = limit
        }
        return try modelContext.fetch(descriptor).map(EventMapper.domain(from:))
    }

    func mark(_ ids: [UUID], as status: EventStatus) throws {
        guard !ids.isEmpty else { return }
        let raw = status.rawValue
        for entity in try entities(withIDs: ids) {
            entity.statusRaw = raw
        }
        try modelContext.save()
    }

    func markFailed(_ ids: [UUID], attemptedAt date: Date) throws {
        guard !ids.isEmpty else { return }
        let raw = EventStatus.failed.rawValue
        for entity in try entities(withIDs: ids) {
            entity.statusRaw = raw
            entity.retryCount += 1
            entity.lastAttemptAt = date
        }
        try modelContext.save()
    }

    func incrementRetry(_ ids: [UUID]) throws {
        guard !ids.isEmpty else { return }
        for entity in try entities(withIDs: ids) {
            entity.retryCount += 1
        }
        try modelContext.save()
    }

    func failedEvents() throws -> [StoredEvent] {
        let failedRaw = EventStatus.failed.rawValue
        let descriptor = FetchDescriptor<EventEntity>(
            predicate: #Predicate { $0.statusRaw == failedRaw },
            sortBy: [SortDescriptor(\.timestamp, order: .forward)]
        )
        return try modelContext.fetch(descriptor).map(EventMapper.stored(from:))
    }

    func counts() throws -> [EventStatus: Int] {
        var result: [EventStatus: Int] = [:]
        for status in EventStatus.allCases {
            let raw = status.rawValue
            let descriptor = FetchDescriptor<EventEntity>(
                predicate: #Predicate { $0.statusRaw == raw }
            )
            result[status] = try modelContext.fetchCount(descriptor)
        }
        return result
    }

    func allStored() throws -> [StoredEvent] {
        let descriptor = FetchDescriptor<EventEntity>(
            sortBy: [SortDescriptor(\.timestamp, order: .forward)]
        )
        return try modelContext.fetch(descriptor).map(EventMapper.stored(from:))
    }

    func deleteAll() throws {
        try modelContext.delete(model: EventEntity.self)
        try modelContext.save()
    }

    // MARK: - Helpers

    /// Fetches the entities matching the given ids in a single query.
    private func entities(withIDs ids: [UUID]) throws -> [EventEntity] {
        let descriptor = FetchDescriptor<EventEntity>(
            predicate: #Predicate { ids.contains($0.id) }
        )
        return try modelContext.fetch(descriptor)
    }
}
