//
//  TrackLiteManager.swift
//  TrackLite
//
//  Created by BitFuse on 06/08/2026.
//

import Foundation

/// Coordinator behind the public facade.
///
/// The manager is an `actor`, so it safely owns the mutable SDK state (the
/// current user id) and serializes every operation. It depends on the
/// `EventRepository` abstraction rather than SwiftData directly, which keeps it
/// testable and lets the upload/retry layers plug in during later phases.
actor TrackLiteManager {

    private let config: TrackLiteConfig
    private let repository: any EventRepository
    private let uploadManager: UploadManager
    private var userId: String?

    init(
        config: TrackLiteConfig,
        repository: any EventRepository,
        service: any AnalyticsService
    ) {
        self.config = config
        self.repository = repository
        self.uploadManager = UploadManager(
            repository: repository,
            service: service,
            batchSize: config.batchSize,
            debugMode: config.debugMode
        )
    }

    // MARK: - Identity

    var currentUserId: String? { userId }

    func setUserId(_ id: String) {
        userId = id
        TrackLiteLog.debug("setUserId(\(id))", enabled: config.debugMode)
    }

    func clearUser() {
        userId = nil
        TrackLiteLog.debug("clearUser", enabled: config.debugMode)
    }

    // MARK: - Tracking

    /// Builds an event with the current user id and persists it as `pending`.
    ///
    /// The timestamp is captured at the public call site and passed in, so the
    /// recorded time reflects when `track` was called, not when it drained.
    func track(name: String, properties: [String: String], timestamp: Date) async {
        let event = TrackLiteEvent(
            name: name,
            timestamp: timestamp,
            userId: userId,
            properties: properties
        )
        do {
            try await repository.save(event)
            TrackLiteLog.debug(
                "persisted \(name) [pending] id=\(event.id)",
                enabled: config.debugMode
            )
        } catch {
            TrackLiteLog.debug(
                "failed to persist \(name): \(error)",
                enabled: config.debugMode
            )
        }
    }

    // MARK: - Upload

    /// Triggers an immediate upload run of any pending events.
    @discardableResult
    func flush() async -> UploadOutcome {
        await uploadManager.upload()
    }

    // MARK: - Queue reads (dashboard / diagnostics)

    func statusCounts() async -> [EventStatus: Int] {
        (try? await repository.counts()) ?? [:]
    }

    func pendingEvents(limit: Int = .max) async -> [TrackLiteEvent] {
        (try? await repository.pending(limit: limit)) ?? []
    }

    func allStored() async -> [StoredEvent] {
        (try? await repository.allStored()) ?? []
    }
}
