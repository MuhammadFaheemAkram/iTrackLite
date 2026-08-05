//
//  AnalyticsService.swift
//  TrackLite
//
//  Created by BitFuse on 06/08/2026.
//

import Foundation

/// The (fake) analytics backend the SDK uploads batches to.
///
/// Modeled as a protocol so the network layer can be faked in the SDK, swapped
/// for a real `URLSession` implementation later, and substituted in tests —
/// without any caller changes.
protocol AnalyticsService: Sendable {
    /// Uploads a batch of events. Throws to signal the whole batch failed.
    func upload(_ events: [EventDTO]) async throws -> UploadResponse
}

/// Server acknowledgment for an uploaded batch.
struct UploadResponse: Sendable, Equatable {
    /// Number of events the server accepted.
    let receivedCount: Int
}

/// Errors surfaced by an `AnalyticsService`.
enum AnalyticsError: Error, Equatable {
    /// The backend rejected the batch (retryable).
    case serverUnavailable
}
