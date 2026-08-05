//
//  TrackLiteEvent.swift
//  TrackLite
//
//  Created by BitFuse on 06/08/2026.
//

import Foundation

/// A single analytics event as seen by the public API.
///
/// This is the immutable domain model. The persisted representation
/// (`EventEntity`) and the wire representation (`EventDTO`) are separate
/// types introduced in later phases, with mappers between them.
public struct TrackLiteEvent: Sendable, Identifiable, Equatable {

    /// Stable identifier assigned at creation; used to dedupe on upload.
    public let id: UUID

    /// Event name, e.g. `"screen_opened"`.
    public let name: String

    /// When the event was recorded.
    public let timestamp: Date

    /// The user id active when the event was tracked, if any.
    public let userId: String?

    /// Arbitrary string-keyed metadata attached to the event.
    public let properties: [String: String]

    public init(
        id: UUID = UUID(),
        name: String,
        timestamp: Date = Date(),
        userId: String? = nil,
        properties: [String: String] = [:]
    ) {
        self.id = id
        self.name = name
        self.timestamp = timestamp
        self.userId = userId
        self.properties = properties
    }
}
