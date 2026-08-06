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
    private let monitor: any NetworkMonitor
    private var userId: String?

    /// Optimistically assume online until the monitor says otherwise.
    private var isOnline = true
    private var monitorTask: Task<Void, Never>?

    init(
        config: TrackLiteConfig,
        repository: any EventRepository,
        service: any AnalyticsService,
        monitor: any NetworkMonitor,
        policy: BackoffPolicy
    ) {
        self.config = config
        self.repository = repository
        self.monitor = monitor
        self.uploadManager = UploadManager(
            repository: repository,
            service: service,
            batchSize: config.batchSize,
            policy: policy,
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

    // MARK: - Connectivity

    /// Starts consuming the network monitor's stream. Safe to call once.
    func startMonitoring() {
        guard monitorTask == nil else { return }
        let stream = monitor.isOnline
        monitorTask = Task { [weak self] in
            for await online in stream {
                await self?.setOnline(online)
            }
        }
    }

    /// Cancels network monitoring (used on shutdown).
    func stop() {
        monitorTask?.cancel()
        monitorTask = nil
    }

    /// Applies a connectivity change. On a transition back to online, the
    /// pending queue is drained immediately.
    func setOnline(_ online: Bool) async {
        let reconnected = online && !isOnline
        isOnline = online
        TrackLiteLog.debug("network \(online ? "online" : "offline")", enabled: config.debugMode)
        if reconnected {
            _ = await flush()
        }
    }

    // MARK: - Upload

    /// Triggers an immediate upload run of any pending events.
    ///
    /// Suppressed while offline: events keep persisting locally and are drained
    /// when connectivity returns.
    @discardableResult
    func flush() async -> UploadOutcome {
        guard isOnline else {
            TrackLiteLog.debug("flush suppressed — offline", enabled: config.debugMode)
            return UploadOutcome(skipped: true)
        }
        return await uploadManager.upload()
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
