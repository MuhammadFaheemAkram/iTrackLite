//
//  TrackLiteStatistics.swift
//  TrackLite
//
//  Created by BitFuse on 06/08/2026.
//

import Foundation

/// A read-only snapshot of the SDK's current state, for debugging and dashboards.
///
/// Everything here is derived from the durable queue and the manager's state at
/// the moment `TrackLite.statistics()` is called — it is a value, not a live
/// binding, so poll it to refresh.
public struct TrackLiteStatistics: Sendable, Equatable {

    /// Number of events in each status.
    public let counts: [EventStatus: Int]

    /// The user id currently attached to new events, if any.
    public let currentUserId: String?

    /// When the last upload run attempted to send a batch, if ever.
    public let lastUploadAt: Date?

    /// Whether the SDK currently considers itself online.
    public let isOnline: Bool

    public init(
        counts: [EventStatus: Int] = [:],
        currentUserId: String? = nil,
        lastUploadAt: Date? = nil,
        isOnline: Bool = true
    ) {
        self.counts = counts
        self.currentUserId = currentUserId
        self.lastUploadAt = lastUploadAt
        self.isOnline = isOnline
    }

    /// Count for a single status (0 when absent).
    public func count(_ status: EventStatus) -> Int {
        counts[status] ?? 0
    }

    /// Total events tracked (across all statuses).
    public var total: Int {
        counts.values.reduce(0, +)
    }

    /// An empty snapshot, used before the SDK is initialized.
    public static let empty = TrackLiteStatistics()
}
