//
//  ModelContainer+TrackLite.swift
//  TrackLite
//
//  Created by BitFuse on 06/08/2026.
//

import Foundation
import SwiftData

extension ModelContainer {

    /// Builds the SDK's own `ModelContainer` for the event queue.
    ///
    /// The SDK owns this container so the host app's SwiftData stack is never
    /// touched. Pass `inMemory: true` for tests (and previews) so nothing is
    /// written to disk.
    static func trackLite(inMemory: Bool = false) throws -> ModelContainer {
        let configuration = ModelConfiguration(
            "TrackLite",
            schema: Schema([EventEntity.self]),
            isStoredInMemoryOnly: inMemory
        )
        return try ModelContainer(
            for: EventEntity.self,
            configurations: configuration
        )
    }
}
