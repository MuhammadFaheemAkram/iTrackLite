//
//  TrackLite.swift
//  TrackLite
//
//  Created by BitFuse on 06/08/2026.
//

import Foundation
import SwiftData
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
/// The public methods are synchronous and non-blocking. Each mutating call is
/// forwarded to the actor-based ``TrackLiteManager`` through a serial task
/// chain, so operations run in call order (e.g. a `setUserId` before a `track`
/// is always applied first) without the caller ever awaiting.
///
/// > Phase 2: `track` now persists events to the durable SwiftData queue as
/// > `pending`. Upload, batching, and retry arrive in Phases 3–4 behind this
/// > same API.
public enum TrackLite {

    // MARK: - Runtime state

    private struct Runtime {
        var manager: TrackLiteManager?
        var debugMode = false
        /// Tail of the serial task chain used to preserve call ordering.
        var tail: Task<Void, Never>?
    }

    private static let state = OSAllocatedUnfairLock(initialState: Runtime())

    // MARK: - Lifecycle

    /// Configures the SDK. Must be called once, typically at app launch.
    public static func initialize(config: TrackLiteConfig) {
        do {
            let container = try ModelContainer.trackLite()
            let store = EventStore(modelContainer: container)
            let service = FakeAnalyticsService(debugMode: config.debugMode)
            let manager = TrackLiteManager(config: config, repository: store, service: service)
            state.withLock {
                $0.manager = manager
                $0.debugMode = config.debugMode
                $0.tail = nil
            }
            TrackLiteLog.debug(
                "initialized (apiKey: \(config.apiKey), batchSize: \(config.batchSize))",
                enabled: config.debugMode
            )
        } catch {
            TrackLiteLog.debug(
                "initialization failed: \(error)",
                enabled: config.debugMode
            )
        }
    }

    /// Tears down the SDK, releasing configuration and identity.
    public static func shutdown() {
        let debug = state.withLock { $0.debugMode }
        state.withLock {
            $0.tail?.cancel()
            $0.manager = nil
            $0.tail = nil
            $0.debugMode = false
        }
        TrackLiteLog.debug("shutdown", enabled: debug)
    }

    // MARK: - User identity

    /// Associates subsequently tracked events with a user id.
    public static func setUserId(_ userId: String) {
        enqueue { await $0.setUserId(userId) }
    }

    /// Clears the current user id (e.g. on sign-out).
    public static func clearUser() {
        enqueue { await $0.clearUser() }
    }

    // MARK: - Tracking

    /// Records an analytics event, persisting it immediately as `pending` so
    /// nothing is lost before upload.
    public static func track(name: String, properties: [String: String] = [:]) {
        let timestamp = Date()
        enqueue { await $0.track(name: name, properties: properties, timestamp: timestamp) }
    }

    /// Requests an immediate upload of any pending events.
    ///
    /// Enqueued on the serial chain so it runs after any pending `track` calls,
    /// guaranteeing those events are persisted before the upload reads the queue.
    public static func flush() {
        enqueue { _ = await $0.flush() }
    }

    // MARK: - Serial dispatch

    /// Forwards an operation to the manager, chaining it after any previously
    /// enqueued work so calls execute in submission order without blocking.
    private static func enqueue(
        _ operation: @escaping @Sendable (TrackLiteManager) async -> Void
    ) {
        state.withLock { runtime in
            guard let manager = runtime.manager else { return }
            let previous = runtime.tail
            runtime.tail = Task {
                await previous?.value
                await operation(manager)
            }
        }
    }
}
