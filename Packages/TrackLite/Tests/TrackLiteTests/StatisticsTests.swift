//
//  StatisticsTests.swift
//  TrackLite
//
//  Created by BitFuse on 06/08/2026.
//

import Foundation
import SwiftData
import Testing
@testable import TrackLite

@Suite("TrackLiteStatistics value")
struct TrackLiteStatisticsValueTests {

    @Test("count and total derive from the counts dictionary")
    func countAndTotal() {
        let stats = TrackLiteStatistics(counts: [.pending: 3, .sent: 5, .failed: 2])
        #expect(stats.count(.pending) == 3)
        #expect(stats.count(.sending) == 0)   // absent → 0
        #expect(stats.total == 10)
    }

    @Test("empty snapshot is all zeros")
    func emptyIsZero() {
        #expect(TrackLiteStatistics.empty.total == 0)
        #expect(TrackLiteStatistics.empty.currentUserId == nil)
        #expect(TrackLiteStatistics.empty.lastUploadAt == nil)
    }
}

@Suite("Manager statistics surface")
struct ManagerStatisticsTests {

    private func makeManager(
        service: any AnalyticsService = RecordingAnalyticsService()
    ) throws -> TrackLiteManager {
        let store = EventStore(modelContainer: try ModelContainer.trackLite(inMemory: true))
        return TrackLiteManager(
            config: TrackLiteConfig(apiKey: "demo_key"),
            repository: store,
            service: service,
            monitor: FakeNetworkMonitor(),
            policy: BackoffPolicy()
        )
    }

    @Test("statistics reflect counts and current user")
    func statisticsReflectState() async throws {
        let manager = try makeManager()
        await manager.setUserId("user_7")
        for i in 0..<3 {
            await manager.track(name: "e\(i)", properties: [:], timestamp: Date())
        }

        let stats = await manager.statistics()
        #expect(stats.count(.pending) == 3)
        #expect(stats.total == 3)
        #expect(stats.currentUserId == "user_7")
    }

    @Test("lastUploadAt is nil until a flush does work, then set")
    func lastUploadTimestamp() async throws {
        let manager = try makeManager()
        #expect(await manager.statistics().lastUploadAt == nil)

        await manager.track(name: "e", properties: [:], timestamp: Date())
        _ = await manager.flush()

        #expect(await manager.statistics().lastUploadAt != nil)
        #expect(await manager.statistics().count(.sent) == 1)
    }

    @Test("an empty flush leaves lastUploadAt nil")
    func emptyFlushNoTimestamp() async throws {
        let manager = try makeManager()
        _ = await manager.flush()   // nothing pending
        #expect(await manager.statistics().lastUploadAt == nil)
    }
}

@Suite("Connectivity override (demo control)")
struct ConnectivityOverrideTests {

    private func makeManager() throws -> TrackLiteManager {
        let store = EventStore(modelContainer: try ModelContainer.trackLite(inMemory: true))
        return TrackLiteManager(
            config: TrackLiteConfig(apiKey: "demo_key"),
            repository: store,
            service: RecordingAnalyticsService(),
            monitor: FakeNetworkMonitor(),
            policy: BackoffPolicy()
        )
    }

    @Test("forcing offline suppresses flush even when the monitor is online")
    func overrideOfflineSuppresses() async throws {
        let manager = try makeManager()
        await manager.setOnline(true)              // real monitor: online
        await manager.setConnectivityOverride(false)

        await manager.track(name: "e", properties: [:], timestamp: Date())
        let outcome = await manager.flush()

        #expect(outcome.skipped)
        #expect(await manager.statistics().isOnline == false)
        #expect(await manager.statistics().count(.pending) == 1)
    }

    @Test("forcing back online drains the queue")
    func overrideOnlineDrains() async throws {
        let manager = try makeManager()
        await manager.setConnectivityOverride(false)
        for i in 0..<3 {
            await manager.track(name: "e\(i)", properties: [:], timestamp: Date())
        }

        await manager.setConnectivityOverride(true)   // awaits the drain

        #expect(await manager.statistics().count(.sent) == 3)
        #expect(await manager.statistics().isOnline)
    }
}

@Suite("FakeAnalyticsService failure rate control")
struct FakeServiceControlTests {

    @Test("setFailureRate flips behavior between success and failure")
    func settableFailureRate() async throws {
        let service = FakeAnalyticsService(failureRate: 0, latency: .zero)
        let dtos = [EventMapper.dto(from: TrackLiteEvent(name: "e"))]

        _ = try await service.upload(dtos)          // rate 0 → succeeds

        await service.setFailureRate(1)
        await #expect(throws: AnalyticsError.self) {
            _ = try await service.upload(dtos)       // rate 1 → fails
        }

        await service.setFailureRate(0)
        _ = try await service.upload(dtos)           // back to succeeding
    }
}
