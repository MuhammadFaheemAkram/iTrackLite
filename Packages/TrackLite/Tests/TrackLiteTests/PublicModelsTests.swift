//
//  PublicModelsTests.swift
//  TrackLite
//
//  Created by BitFuse on 06/08/2026.
//

import Foundation
import Testing
@testable import TrackLite

@Suite("Public models")
struct PublicModelsTests {

    @Test("TrackLiteConfig applies documented defaults")
    func configDefaults() {
        let config = TrackLiteConfig(apiKey: "demo_key")

        #expect(config.apiKey == "demo_key")
        #expect(config.batchSize == 20)
        #expect(config.flushInterval == .seconds(900))
        #expect(config.maxRetryCount == 5)
        #expect(config.debugMode == false)
    }

    @Test("TrackLiteConfig honors overrides")
    func configOverrides() {
        let config = TrackLiteConfig(
            apiKey: "k",
            batchSize: 5,
            flushInterval: .seconds(60),
            debugMode: true
        )

        #expect(config.batchSize == 5)
        #expect(config.flushInterval == .seconds(60))
        #expect(config.debugMode)
    }

    @Test("TrackLiteEvent populates all fields")
    func eventCreation() {
        let id = UUID()
        let when = Date(timeIntervalSince1970: 1_000)
        let event = TrackLiteEvent(
            id: id,
            name: "screen_opened",
            timestamp: when,
            userId: "user_123",
            properties: ["screen": "Home"]
        )

        #expect(event.id == id)
        #expect(event.name == "screen_opened")
        #expect(event.timestamp == when)
        #expect(event.userId == "user_123")
        #expect(event.properties["screen"] == "Home")
    }

    @Test("TrackLiteEvent defaults leave userId nil and properties empty")
    func eventDefaults() {
        let event = TrackLiteEvent(name: "button_clicked")

        #expect(event.userId == nil)
        #expect(event.properties.isEmpty)
    }

    @Test("EventStatus is backed by stable raw values")
    func eventStatusRawValues() {
        #expect(EventStatus.pending.rawValue == "pending")
        #expect(EventStatus.sending.rawValue == "sending")
        #expect(EventStatus.sent.rawValue == "sent")
        #expect(EventStatus.failed.rawValue == "failed")
        #expect(EventStatus.allCases.count == 4)
    }
}

@Suite("TrackLite facade — Phase 1 smoke")
struct FacadeSmokeTests {

    @Test("Public API is callable without crashing")
    func lifecycleIsCallable() {
        // Phase 1 methods are stubs; this simply exercises the public surface.
        TrackLite.initialize(config: TrackLiteConfig(apiKey: "demo_key", debugMode: true))
        TrackLite.setUserId("user_123")
        TrackLite.track(name: "screen_opened", properties: ["screen": "Home"])
        TrackLite.track(name: "button_clicked")
        TrackLite.flush()
        TrackLite.clearUser()
        TrackLite.shutdown()
    }
}
