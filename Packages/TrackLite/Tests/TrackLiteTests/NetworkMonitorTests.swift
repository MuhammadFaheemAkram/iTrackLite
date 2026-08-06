//
//  NetworkMonitorTests.swift
//  TrackLite
//
//  Created by BitFuse on 06/08/2026.
//

import Foundation
import SwiftData
import Testing
@testable import TrackLite

@Suite("Network monitor integration")
struct NetworkMonitorTests {

    private func makeManager(
        monitor: any NetworkMonitor
    ) throws -> TrackLiteManager {
        let store = EventStore(modelContainer: try ModelContainer.trackLite(inMemory: true))
        return TrackLiteManager(
            config: TrackLiteConfig(apiKey: "demo_key"),
            repository: store,
            service: RecordingAnalyticsService(),
            monitor: monitor,
            policy: BackoffPolicy()
        )
    }

    @Test("the fake monitor's stream yields the values pushed to it")
    func fakeStreamYields() async {
        let monitor = FakeNetworkMonitor(initiallyOnline: true)
        var received: [Bool] = []

        let consumer = Task {
            var values: [Bool] = []
            for await online in monitor.isOnline {
                values.append(online)
                if values.count == 3 { break }
            }
            return values
        }

        monitor.send(false)
        monitor.send(true)
        received = await consumer.value

        #expect(received == [true, false, true])
    }

    @Test("while offline, flush is suppressed and events stay pending")
    func offlineSuppressesUpload() async throws {
        let manager = try makeManager(monitor: FakeNetworkMonitor())
        await manager.setOnline(false)

        for i in 0..<3 {
            await manager.track(name: "e\(i)", properties: [:], timestamp: Date())
        }
        let outcome = await manager.flush()

        #expect(outcome.skipped)
        #expect(await manager.statusCounts()[.pending] == 3)
        #expect(await manager.statusCounts()[.sent] == 0)
    }

    @Test("reconnecting drains the pending queue")
    func reconnectDrainsQueue() async throws {
        let manager = try makeManager(monitor: FakeNetworkMonitor())

        await manager.setOnline(false)
        for i in 0..<4 {
            await manager.track(name: "e\(i)", properties: [:], timestamp: Date())
        }
        #expect(await manager.statusCounts()[.pending] == 4)

        // setOnline awaits the drain triggered by the offline→online transition.
        await manager.setOnline(true)

        #expect(await manager.statusCounts()[.sent] == 4)
        #expect(await manager.statusCounts()[.pending] == 0)
    }

    @Test("staying online across updates does not re-drain unnecessarily")
    func onlineToOnlineDoesNotReflush() async throws {
        let manager = try makeManager(monitor: FakeNetworkMonitor())
        await manager.setOnline(true)   // already online → no transition

        await manager.track(name: "e", properties: [:], timestamp: Date())
        // Still pending because no reconnect happened and we didn't call flush.
        #expect(await manager.statusCounts()[.pending] == 1)
    }
}
