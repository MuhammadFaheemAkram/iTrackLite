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
/// It translates UI intents into TrackLite public-API calls. In Phase 1 the
/// SDK is stubbed, so the only observable state is a local session counter;
/// live queue statistics arrive from the SDK in Phase 5.
@MainActor
@Observable
final class DashboardModel {

    /// Events tracked since launch — local demo signal that the buttons work.
    private(set) var totalTracked = 0

    /// Mirror of the id we last handed to `TrackLite.setUserId`.
    private(set) var currentUserId: String?

    // MARK: - Identity

    func setUser() {
        let id = "user_\(Int.random(in: 100...999))"
        TrackLite.setUserId(id)
        currentUserId = id
    }

    func clearUser() {
        TrackLite.clearUser()
        currentUserId = nil
    }

    // MARK: - Demo events

    func trackScreenOpened() {
        TrackLite.track(name: "screen_opened", properties: ["screen": "Dashboard"])
        totalTracked += 1
    }

    func trackButtonClicked() {
        TrackLite.track(name: "button_clicked")
        totalTracked += 1
    }

    func trackPurchase() {
        TrackLite.track(
            name: "purchase",
            properties: ["item": "pro_upgrade", "price": "9.99", "currency": "USD"]
        )
        totalTracked += 1
    }

    // MARK: - Upload

    func flush() {
        TrackLite.flush()
    }
}
