//
//  EventEntity.swift
//  TrackLite
//
//  Created by BitFuse on 06/08/2026.
//

import Foundation
import SwiftData

/// SwiftData persistence model for a queued analytics event.
///
/// This is deliberately a "dumb" storage record: `status` is persisted as a
/// raw `String` (`statusRaw`) so it can be used inside `#Predicate`, and the
/// event properties are stored as JSON-encoded `payload`. Conversions to/from
/// the domain (`TrackLiteEvent`) and wire (`EventDTO`) types live in
/// `EventMapper`, keeping storage concerns out of the public API.
@Model
final class EventEntity {

    /// Matches `TrackLiteEvent.id`; unique so re-inserting an event upserts
    /// rather than duplicating it.
    @Attribute(.unique) var id: UUID

    var name: String
    var timestamp: Date
    var userId: String?

    /// JSON-encoded `[String: String]` property bag.
    var payload: Data

    /// `EventStatus.rawValue`; stored as a string for predicate support.
    var statusRaw: String

    /// Number of failed upload attempts so far (drives backoff).
    var retryCount: Int

    /// When the last upload attempt failed; `nil` until the first failure.
    /// Combined with `retryCount` and the `BackoffPolicy`, it decides when a
    /// failed event is due for another attempt.
    var lastAttemptAt: Date?

    init(
        id: UUID,
        name: String,
        timestamp: Date,
        userId: String?,
        payload: Data,
        statusRaw: String,
        retryCount: Int,
        lastAttemptAt: Date? = nil
    ) {
        self.id = id
        self.name = name
        self.timestamp = timestamp
        self.userId = userId
        self.payload = payload
        self.statusRaw = statusRaw
        self.retryCount = retryCount
        self.lastAttemptAt = lastAttemptAt
    }
}
