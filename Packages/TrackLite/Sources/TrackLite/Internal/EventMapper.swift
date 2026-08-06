//
//  EventMapper.swift
//  TrackLite
//
//  Created by BitFuse on 06/08/2026.
//

import Foundation

/// Pure conversions between the three event representations:
/// domain (`TrackLiteEvent`), persistence (`EventEntity`), and wire (`EventDTO`).
///
/// Keeping mapping in one place means each layer's type can change for its own
/// reasons without leaking into the others.
enum EventMapper {

    private static let encoder = JSONEncoder()
    private static let decoder = JSONDecoder()

    // MARK: - Property bag <-> Data

    /// Encodes a string property bag to JSON `Data`. Falls back to an empty
    /// object on the (practically impossible) encode failure so tracking a
    /// bad payload never crashes the host app.
    static func encode(_ properties: [String: String]) -> Data {
        (try? encoder.encode(properties)) ?? Data("{}".utf8)
    }

    /// Decodes JSON `Data` back into a property bag, tolerating corruption.
    static func decode(_ data: Data) -> [String: String] {
        (try? decoder.decode([String: String].self, from: data)) ?? [:]
    }

    // MARK: - Domain -> Persistence

    static func entity(
        from event: TrackLiteEvent,
        status: EventStatus = .pending,
        retryCount: Int = 0
    ) -> EventEntity {
        EventEntity(
            id: event.id,
            name: event.name,
            timestamp: event.timestamp,
            userId: event.userId,
            payload: encode(event.properties),
            statusRaw: status.rawValue,
            retryCount: retryCount
        )
    }

    // MARK: - Persistence -> Domain / snapshot

    static func domain(from entity: EventEntity) -> TrackLiteEvent {
        TrackLiteEvent(
            id: entity.id,
            name: entity.name,
            timestamp: entity.timestamp,
            userId: entity.userId,
            properties: decode(entity.payload)
        )
    }

    static func stored(from entity: EventEntity) -> StoredEvent {
        StoredEvent(
            event: domain(from: entity),
            status: EventStatus(rawValue: entity.statusRaw) ?? .pending,
            retryCount: entity.retryCount,
            lastAttemptAt: entity.lastAttemptAt
        )
    }

    // MARK: - Domain -> Wire

    static func dto(from event: TrackLiteEvent) -> EventDTO {
        EventDTO(
            id: event.id,
            name: event.name,
            timestamp: event.timestamp,
            userId: event.userId,
            properties: event.properties
        )
    }
}
