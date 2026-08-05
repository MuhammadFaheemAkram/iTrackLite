//
//  EventDTO.swift
//  TrackLite
//
//  Created by BitFuse on 06/08/2026.
//

import Foundation

/// Wire representation of an event, sent to the (fake) analytics backend.
///
/// Kept separate from the domain model so the network contract can evolve
/// independently of the public API. Used by the upload pipeline in Phase 3.
struct EventDTO: Codable, Sendable, Equatable, Identifiable {
    let id: UUID
    let name: String
    let timestamp: Date
    let userId: String?
    let properties: [String: String]
}
