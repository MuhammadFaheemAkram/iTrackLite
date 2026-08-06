//
//  ActorConcurrencyTests.swift
//  TrackLite
//
//  Created by BitFuse on 06/08/2026.
//

import Foundation
import SwiftData
import Testing
@testable import TrackLite

/// Verifies the actor-guarded queue stays consistent when hammered from many
/// tasks at once — no events lost, none duplicated.
@Suite("Actor queue concurrency")
struct ActorConcurrencyTests {

    private func makeManager() throws -> TrackLiteManager {
        let container = try ModelContainer.trackLite(inMemory: true)
        return TrackLiteManager(
            config: TrackLiteConfig(apiKey: "demo_key"),
            repository: EventStore(modelContainer: container),
            service: RecordingAnalyticsService(),
            monitor: FakeNetworkMonitor(),
            policy: BackoffPolicy()
        )
    }

    @Test("200 concurrent tracks persist exactly 200 unique events")
    func concurrentTracksAreConsistent() async throws {
        let manager = try makeManager()
        let total = 200

        await withTaskGroup(of: Void.self) { group in
            for i in 0..<total {
                group.addTask {
                    await manager.track(
                        name: "event_\(i)",
                        properties: ["index": "\(i)"],
                        timestamp: Date()
                    )
                }
            }
        }

        let stored = await manager.allStored()
        let uniqueIDs = Set(stored.map(\.id))
        let uniqueNames = Set(stored.map(\.event.name))

        #expect(stored.count == total)          // nothing lost
        #expect(uniqueIDs.count == total)        // nothing duplicated
        #expect(uniqueNames.count == total)      // every event distinct
        #expect(await manager.statusCounts()[.pending] == total)
    }

    @Test("concurrent saves directly on the store are all durable")
    func concurrentStoreSaves() async throws {
        let container = try ModelContainer.trackLite(inMemory: true)
        let store = EventStore(modelContainer: container)
        let total = 150

        await withTaskGroup(of: Void.self) { group in
            for i in 0..<total {
                group.addTask {
                    try? await store.save(
                        TrackLiteEvent(name: "e\(i)", timestamp: Date(timeIntervalSince1970: Double(i)))
                    )
                }
            }
        }

        #expect(try await store.pending(limit: .max).count == total)
    }
}
