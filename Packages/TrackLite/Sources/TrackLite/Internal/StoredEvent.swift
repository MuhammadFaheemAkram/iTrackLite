//
//  StoredEvent.swift
//  TrackLite
//
//  Created by BitFuse on 06/08/2026.
//

import Foundation

/// A snapshot of a persisted event together with its queue metadata.
///
/// The public `TrackLiteEvent` intentionally has no status/retry fields, so
/// internal callers (the dashboard statistics surface, the retry engine, and
/// tests) use this richer, `Sendable` value to read queue state without
/// touching a non-`Sendable` `EventEntity` off the store's actor.
struct StoredEvent: Sendable, Identifiable, Equatable {
    let event: TrackLiteEvent
    let status: EventStatus
    let retryCount: Int

    var id: UUID { event.id }
}
