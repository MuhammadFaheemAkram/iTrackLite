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

    /// Last value reported by the real network monitor.
    private var pathOnline = true
    /// Debug override forcing connectivity on/off; `nil` follows the monitor.
    private var connectivityOverride: Bool?
    /// The effective online state at the last reconcile (to detect reconnects).
    private var lastEffectiveOnline = true
    private var monitorTask: Task<Void, Never>?

    /// When the last upload run attempted a batch (for the dashboard).
    private var lastUploadAt: Date?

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

    /// The connectivity the SDK is acting on (override wins over the monitor).
    private var effectiveOnline: Bool { connectivityOverride ?? pathOnline }

    /// Applies a real-monitor connectivity change.
    func setOnline(_ online: Bool) async {
        pathOnline = online
        await reconcileConnectivity()
    }

    /// Demo control: force online/offline (`nil` returns to the real monitor).
    func setConnectivityOverride(_ value: Bool?) async {
        connectivityOverride = value
        await reconcileConnectivity()
    }

    /// Recomputes the effective connectivity and drains on a reconnect.
    private func reconcileConnectivity() async {
        let online = effectiveOnline
        let reconnected = online && !lastEffectiveOnline
        lastEffectiveOnline = online
        TrackLiteLog.debug("connectivity \(online ? "online" : "offline")", enabled: config.debugMode)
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
        guard effectiveOnline else {
            TrackLiteLog.debug("flush suppressed — offline", enabled: config.debugMode)
            return UploadOutcome(skipped: true)
        }
        let outcome = await uploadManager.upload()
        if !outcome.skipped, outcome.batchCount > 0 {
            lastUploadAt = Date()
        }
        return outcome
    }

    // MARK: - Queue reads (dashboard / diagnostics)

    /// A consistent snapshot of counts, identity, last upload, and connectivity.
    func statistics() async -> TrackLiteStatistics {
        TrackLiteStatistics(
            counts: (try? await repository.counts()) ?? [:],
            currentUserId: userId,
            lastUploadAt: lastUploadAt,
            isOnline: effectiveOnline
        )
    }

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
