//
//  TrackLiteLog.swift
//  TrackLite
//
//  Created by BitFuse on 06/08/2026.
//

import Foundation
import os

/// Thin wrapper around `os.Logger` used for the SDK's `debugMode` output.
///
/// Kept internal so the SDK never leaks a logging dependency to host apps.
enum TrackLiteLog {

    private static let logger = Logger(subsystem: "com.bitfuse.tracklite", category: "TrackLite")

    /// Emits a debug line only when the SDK was initialized with `debugMode`.
    static func debug(_ message: @autoclosure () -> String, enabled: Bool) {
        guard enabled else { return }
        let text = message()
        logger.debug("TrackLite ▸ \(text, privacy: .public)")
    }
}
