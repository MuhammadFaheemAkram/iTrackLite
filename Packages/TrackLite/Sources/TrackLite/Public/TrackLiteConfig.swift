//
//  TrackLiteConfig.swift
//  TrackLite
//
//  Created by BitFuse on 06/08/2026.
//

import Foundation

/// Configuration supplied by the host app when initializing the SDK.
///
/// A `Sendable` value type so it can be safely handed to the internal
/// actor-based manager introduced in later phases.
public struct TrackLiteConfig: Sendable {

    /// API key identifying the project on the (fake) analytics backend.
    public var apiKey: String

    /// Number of events uploaded per network request.
    public var batchSize: Int

    /// How often the SDK attempts a periodic background flush.
    public var flushInterval: Duration

    /// Maximum number of failed attempts before an event stops being retried
    /// and is kept as a durable dead-letter record.
    public var maxRetryCount: Int

    /// Enables verbose logging useful while integrating the SDK.
    public var debugMode: Bool

    public init(
        apiKey: String,
        batchSize: Int = 20,
        flushInterval: Duration = .seconds(900),
        maxRetryCount: Int = 5,
        debugMode: Bool = false
    ) {
        self.apiKey = apiKey
        self.batchSize = batchSize
        self.flushInterval = flushInterval
        self.maxRetryCount = maxRetryCount
        self.debugMode = debugMode
    }
}
