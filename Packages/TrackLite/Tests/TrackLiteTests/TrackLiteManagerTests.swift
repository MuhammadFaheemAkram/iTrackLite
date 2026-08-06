//
//  TrackLiteManagerTests.swift
//  TrackLite
//
//  Created by BitFuse on 06/08/2026.
//

import Foundation
import Testing
@testable import TrackLite

@Suite("TrackLiteManager")
struct TrackLiteManagerTests {

    private func makeManager(
        repository: any EventRepository,
        service: any AnalyticsService = RecordingAnalyticsService(),
        monitor: any NetworkMonitor = FakeNetworkMonitor()
    ) -> TrackLiteManager {
        TrackLiteManager(
            config: TrackLiteConfig(apiKey: "demo_key"),
            repository: repository,
            service: service,
            monitor: monitor,
            policy: BackoffPolicy()
        )
    }

    @Test("track without a user leaves userId nil")
    func trackAnonymous() async {
        let repo = FakeEventRepository()
        let manager = makeManager(repository: repo)

        await manager.track(name: "screen_opened", properties: [:], timestamp: Date())

        let stored = await manager.allStored()
        #expect(stored.count == 1)
        #expect(stored.first?.event.userId == nil)
        #expect(stored.first?.status == .pending)
    }

    @Test("setUserId attaches the current user to tracked events")
    func trackAttachesUser() async {
        let repo = FakeEventRepository()
        let manager = makeManager(repository: repo)

        await manager.setUserId("user_123")
        await manager.track(name: "purchase", properties: ["item": "pro"], timestamp: Date())

        let event = await manager.allStored().first?.event
        #expect(await manager.currentUserId == "user_123")
        #expect(event?.userId == "user_123")
        #expect(event?.properties["item"] == "pro")
    }

    @Test("clearUser detaches the user from later events")
    func clearUserDetaches() async {
        let repo = FakeEventRepository()
        let manager = makeManager(repository: repo)

        await manager.setUserId("user_123")
        await manager.clearUser()
        await manager.track(name: "button_clicked", properties: [:], timestamp: Date())

        #expect(await manager.currentUserId == nil)
        #expect(await manager.allStored().first?.event.userId == nil)
    }

    @Test("multiple tracks are all persisted as pending")
    func multipleTracks() async {
        let repo = FakeEventRepository()
        let manager = makeManager(repository: repo)

        for i in 0..<10 {
            await manager.track(name: "e\(i)", properties: [:], timestamp: Date())
        }

        let counts = await manager.statusCounts()
        #expect(counts[.pending] == 10)
        #expect(await manager.pendingEvents().count == 10)
    }

    @Test("flush uploads pending events and marks them sent")
    func flushDrainsPending() async {
        let repo = FakeEventRepository()
        let service = RecordingAnalyticsService()
        let manager = makeManager(repository: repo, service: service)

        for i in 0..<5 {
            await manager.track(name: "e\(i)", properties: [:], timestamp: Date())
        }

        let outcome = await manager.flush()

        #expect(outcome.sent == 5)
        #expect(await manager.statusCounts()[.sent] == 5)
        #expect(await manager.statusCounts()[.pending] == 0)
        #expect(await service.totalReceived == 5)
    }
}
