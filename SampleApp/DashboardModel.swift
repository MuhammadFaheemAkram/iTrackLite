//
//  DashboardModel.swift
//  SampleApp
//
//  Created by BitFuse on 06/08/2026.
//

import Foundation
import Observation
import TrackLite

/// View model backing the debug dashboard.
///
/// It translates UI intents into TrackLite public-API calls and polls the
/// SDK's `statistics()` surface so the dashboard reflects the real queue.
@MainActor
@Observable
final class DashboardModel {

    /// Latest snapshot from the SDK.
    private(set) var stats = TrackLiteStatistics.empty

    /// Demo control state (mirrors what we've pushed to the SDK).
    var simulatedOnline = true
    var failureRate: Double = 0.1

    // MARK: - Refresh

    /// Pulls the current statistics snapshot from the SDK.
    func refresh() async {
        stats = await TrackLite.statistics()
    }

    /// Polls `refresh()` on an interval until the surrounding task is cancelled.
    func pollStatistics() async {
        while !Task.isCancelled {
            await refresh()
            try? await Task.sleep(for: .seconds(1))
        }
    }

    // MARK: - Identity

    func setUser() {
        let id = "user_\(Int.random(in: 100...999))"
        TrackLite.setUserId(id)
    }

    func clearUser() {
        TrackLite.clearUser()
    }

    // MARK: - Demo events

    func trackScreenOpened() {
        TrackLite.track(name: "screen_opened", properties: ["screen": "Dashboard"])
    }

    func trackButtonClicked() {
        TrackLite.track(name: "button_clicked")
    }

    func trackPurchase() {
        TrackLite.track(
            name: "purchase",
            properties: ["item": "pro_upgrade", "price": "9.99", "currency": "USD"]
        )
    }

    // MARK: - Upload + demo toggles

    func flush() {
        TrackLite.flush()
    }

    func setSimulatedOnline(_ online: Bool) {
        simulatedOnline = online
        TrackLite.Debug.setSimulatedOnline(online)
    }

    func setFailureRate(_ rate: Double) {
        failureRate = rate
        TrackLite.Debug.setFailureRate(rate)
    }
}
