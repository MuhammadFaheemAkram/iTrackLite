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

    /// Number of failed upload attempts so far (drives backoff in Phase 4).
    var retryCount: Int

    init(
        id: UUID,
        name: String,
        timestamp: Date,
        userId: String?,
        payload: Data,
        statusRaw: String,
        retryCount: Int
    ) {
        self.id = id
        self.name = name
        self.timestamp = timestamp
        self.userId = userId
        self.payload = payload
        self.statusRaw = statusRaw
        self.retryCount = retryCount
    }
}
