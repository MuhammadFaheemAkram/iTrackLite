//
//  NetworkMonitor.swift
//  TrackLite
//
//  Created by BitFuse on 06/08/2026.
//

import Foundation
import Network

/// Reports connectivity changes to the SDK.
///
/// Modeled as a stream of booleans so the manager can react to transitions:
/// while offline the SDK keeps persisting events but suppresses uploads; when
/// connectivity returns it drains the pending queue.
protocol NetworkMonitor: Sendable {
    /// Emits `true` when online and `false` when offline, current value first.
    var isOnline: AsyncStream<Bool> { get }
}

/// Production `NetworkMonitor` backed by `NWPathMonitor`.
///
/// Each access to `isOnline` starts a fresh `NWPathMonitor` and cancels it when
/// the stream terminates, so there are no dangling monitors.
final class NWPathNetworkMonitor: NetworkMonitor {

    var isOnline: AsyncStream<Bool> {
        AsyncStream { continuation in
            let monitor = NWPathMonitor()
            monitor.pathUpdateHandler = { path in
                continuation.yield(path.status == .satisfied)
            }
            continuation.onTermination = { _ in monitor.cancel() }
            monitor.start(queue: DispatchQueue(label: "com.bitfuse.tracklite.network"))
        }
    }
}
