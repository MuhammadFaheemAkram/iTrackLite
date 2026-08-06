//
//  FakeNetworkMonitor.swift
//  TrackLite
//
//  Created by BitFuse on 06/08/2026.
//

import Foundation
@testable import TrackLite

/// Controllable `NetworkMonitor` for tests: push connectivity changes with
/// `send(_:)`. The stream is created once with an initial value.
final class FakeNetworkMonitor: NetworkMonitor {

    let isOnline: AsyncStream<Bool>
    private let continuation: AsyncStream<Bool>.Continuation

    init(initiallyOnline: Bool = true) {
        (isOnline, continuation) = AsyncStream<Bool>.makeStream()
        continuation.yield(initiallyOnline)
    }

    func send(_ online: Bool) {
        continuation.yield(online)
    }

    func finish() {
        continuation.finish()
    }
}
