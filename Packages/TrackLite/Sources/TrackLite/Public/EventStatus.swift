//
//  EventStatus.swift
//  TrackLite
//
//  Created by BitFuse on 06/08/2026.
//

import Foundation

/// Lifecycle state of a tracked event as it moves through the pipeline.
///
/// `pending` → `sending` → `sent`, or `sending` → `failed` (then retried).
public enum EventStatus: String, Sendable, CaseIterable {
    case pending
    case sending
    case sent
    case failed
}
