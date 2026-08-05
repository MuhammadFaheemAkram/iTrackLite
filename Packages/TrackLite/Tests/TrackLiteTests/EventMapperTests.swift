//
//  EventMapperTests.swift
//  TrackLite
//
//  Created by BitFuse on 06/08/2026.
//

import Foundation
import Testing
@testable import TrackLite

@Suite("Event mapping")
struct EventMapperTests {

    @Test("Property bag survives a JSON encode/decode round trip")
    func payloadRoundTrip() {
        let properties = ["screen": "Home", "index": "3", "flag": "true"]
        let decoded = EventMapper.decode(EventMapper.encode(properties))
        #expect(decoded == properties)
    }

    @Test("Empty property bag encodes and decodes cleanly")
    func emptyPayloadRoundTrip() {
        #expect(EventMapper.decode(EventMapper.encode([:])).isEmpty)
    }

    @Test("Corrupt payload decodes to an empty bag instead of throwing")
    func corruptPayloadIsTolerated() {
        #expect(EventMapper.decode(Data("not json".utf8)).isEmpty)
    }

    @Test("domain(from:) is the inverse of entity(from:)")
    func domainEntityRoundTrip() {
        let event = TrackLiteEvent(
            name: "purchase",
            userId: "user_1",
            properties: ["item": "pro", "price": "9.99"]
        )

        let entity = EventMapper.entity(from: event)
        let restored = EventMapper.domain(from: entity)

        #expect(restored == event)
    }

    @Test("entity(from:) defaults to pending with zero retries")
    func entityDefaults() {
        let entity = EventMapper.entity(from: TrackLiteEvent(name: "x"))
        #expect(entity.statusRaw == EventStatus.pending.rawValue)
        #expect(entity.retryCount == 0)
    }

    @Test("stored(from:) carries status and retry metadata")
    func storedSnapshot() {
        let entity = EventMapper.entity(from: TrackLiteEvent(name: "x"), status: .failed, retryCount: 2)
        let snapshot = EventMapper.stored(from: entity)
        #expect(snapshot.status == .failed)
        #expect(snapshot.retryCount == 2)
    }

    @Test("dto(from:) copies the public fields for the wire")
    func dtoMapping() {
        let event = TrackLiteEvent(name: "screen_opened", userId: "u", properties: ["a": "b"])
        let dto = EventMapper.dto(from: event)
        #expect(dto.id == event.id)
        #expect(dto.name == event.name)
        #expect(dto.userId == event.userId)
        #expect(dto.properties == event.properties)
    }
}
