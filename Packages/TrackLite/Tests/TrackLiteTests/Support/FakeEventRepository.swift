//
//  FakeEventRepository.swift
//  TrackLite
//
//  Created by BitFuse on 06/08/2026.
//

import Foundation
@testable import TrackLite

/// In-memory `EventRepository` used to test `TrackLiteManager` logic without a
/// SwiftData container. An actor so it satisfies `Sendable` and mirrors the
/// serialized access model of the real `EventStore`.
actor FakeEventRepository: EventRepository {

    private(set) var stored: [UUID: StoredEvent] = [:]
    private(set) var saveCount = 0

    func save(_ event: TrackLiteEvent) async throws {
        saveCount += 1
        stored[event.id] = StoredEvent(event: event, status: .pending, retryCount: 0)
    }

    func pending(limit: Int) async throws -> [TrackLiteEvent] {
        let events = stored.values
            .filter { $0.status == .pending }
            .sorted { $0.event.timestamp < $1.event.timestamp }
            .map(\.event)
        return limit == .max ? events : Array(events.prefix(limit))
    }

    func mark(_ ids: [UUID], as status: EventStatus) async throws {
        for id in ids {
            guard let current = stored[id] else { continue }
            stored[id] = StoredEvent(
                event: current.event,
                status: status,
                retryCount: current.retryCount,
                lastAttemptAt: current.lastAttemptAt
            )
        }
    }

    func markFailed(_ ids: [UUID], attemptedAt date: Date) async throws {
        for id in ids {
            guard let current = stored[id] else { continue }
            stored[id] = StoredEvent(
                event: current.event,
                status: .failed,
                retryCount: current.retryCount + 1,
                lastAttemptAt: date
            )
        }
    }

    func incrementRetry(_ ids: [UUID]) async throws {
        for id in ids {
            guard let current = stored[id] else { continue }
            stored[id] = StoredEvent(
                event: current.event,
                status: current.status,
                retryCount: current.retryCount + 1,
                lastAttemptAt: current.lastAttemptAt
            )
        }
    }

    func failedEvents() async throws -> [StoredEvent] {
        stored.values
            .filter { $0.status == .failed }
            .sorted { $0.event.timestamp < $1.event.timestamp }
    }

    func counts() async throws -> [EventStatus: Int] {
        var result: [EventStatus: Int] = [:]
        for status in EventStatus.allCases {
            result[status] = stored.values.filter { $0.status == status }.count
        }
        return result
    }

    func allStored() async throws -> [StoredEvent] {
        stored.values.sorted { $0.event.timestamp < $1.event.timestamp }
    }

    func deleteAll() async throws {
        stored.removeAll()
    }
}
