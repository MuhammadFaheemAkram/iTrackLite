//
//  EventRepository.swift
//  TrackLite
//
//  Created by BitFuse on 06/08/2026.
//

import Foundation

/// Abstraction over the durable event queue.
///
/// Defining the storage contract as a protocol lets the `TrackLiteManager`
/// depend on behavior rather than SwiftData, and lets tests substitute an
/// in-memory fake. The production implementation is the actor-isolated
/// `EventStore`.
protocol EventRepository: Sendable {

    /// Persists a newly tracked event as `pending`.
    func save(_ event: TrackLiteEvent) async throws

    /// Returns up to `limit` pending events, oldest first.
    func pending(limit: Int) async throws -> [TrackLiteEvent]

    /// Sets the status of the given events (e.g. `sending`, `sent`, `failed`).
    func mark(_ ids: [UUID], as status: EventStatus) async throws

    /// Increments the retry counter for the given events.
    func incrementRetry(_ ids: [UUID]) async throws

    /// Count of events grouped by status (for the debug dashboard).
    func counts() async throws -> [EventStatus: Int]

    /// All persisted events as snapshots, oldest first (dashboard/tests).
    func allStored() async throws -> [StoredEvent]

    /// Removes every event from the queue.
    func deleteAll() async throws
}
