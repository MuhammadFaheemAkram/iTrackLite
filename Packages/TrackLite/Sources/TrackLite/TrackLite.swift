//
//  TrackLite.swift
//  TrackLite
//
//  Created by BitFuse on 06/08/2026.
//

import Foundation
import os

/// The public facade and single entry point for the TrackLite Analytics SDK.
///
/// Usage:
/// ```swift
/// TrackLite.initialize(config: TrackLiteConfig(apiKey: "demo_key", debugMode: true))
/// TrackLite.setUserId("user_123")
/// TrackLite.track(name: "screen_opened", properties: ["screen": "Home"])
/// TrackLite.flush()
/// ```
///
/// > Phase 1: methods validate input and log in `debugMode` but do not yet
/// > persist, batch, or upload. The storage, pipeline, and retry layers arrive
/// > in later phases behind this exact same API.
public enum TrackLite {

    // MARK: - Runtime state

    /// Minimal, thread-safe runtime state for the facade.
    ///
    /// A real actor-based `TrackLiteManager` replaces this in Phase 2; the lock
    /// keeps the Phase 1 stub `Sendable`-clean under Swift 6 strict concurrency.
    private struct Runtime: Sendable {
        var config: TrackLiteConfig?
        var userId: String?
    }

    private static let state = OSAllocatedUnfairLock(initialState: Runtime())

    // MARK: - Lifecycle

    /// Configures the SDK. Must be called once, typically at app launch.
    public static func initialize(config: TrackLiteConfig) {
        state.withLock { $0.config = config }
        TrackLiteLog.debug(
            "initialized (apiKey: \(config.apiKey), batchSize: \(config.batchSize))",
            enabled: config.debugMode
        )
    }

    /// Tears down the SDK, releasing configuration and identity.
    public static func shutdown() {
        let debug = isDebug
        state.withLock {
            $0.config = nil
            $0.userId = nil
        }
        TrackLiteLog.debug("shutdown", enabled: debug)
    }

    // MARK: - User identity

    /// Associates subsequently tracked events with a user id.
    public static func setUserId(_ userId: String) {
        state.withLock { $0.userId = userId }
        TrackLiteLog.debug("setUserId(\(userId))", enabled: isDebug)
    }

    /// Clears the current user id (e.g. on sign-out).
    public static func clearUser() {
        state.withLock { $0.userId = nil }
        TrackLiteLog.debug("clearUser", enabled: isDebug)
    }

    // MARK: - Tracking

    /// Records an analytics event with optional string-keyed properties.
    ///
    /// In later phases this persists a `pending` event immediately so nothing
    /// is lost before upload. For now it builds the event and logs it.
    public static func track(name: String, properties: [String: String] = [:]) {
        let snapshot = state.withLock { $0 }
        let event = TrackLiteEvent(
            name: name,
            userId: snapshot.userId,
            properties: properties
        )
        TrackLiteLog.debug(
            "track(\(event.name)) props=\(properties) user=\(snapshot.userId ?? "nil")",
            enabled: snapshot.config?.debugMode ?? false
        )
    }

    /// Requests an immediate upload of any pending events.
    public static func flush() {
        TrackLiteLog.debug("flush requested", enabled: isDebug)
    }

    // MARK: - Helpers

    private static var isDebug: Bool {
        state.withLock { $0.config?.debugMode ?? false }
    }
}
