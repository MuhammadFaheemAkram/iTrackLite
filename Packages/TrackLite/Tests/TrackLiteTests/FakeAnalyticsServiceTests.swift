//
//  FakeAnalyticsServiceTests.swift
//  TrackLite
//
//  Created by BitFuse on 06/08/2026.
//

import Foundation
import Testing
@testable import TrackLite

@Suite("FakeAnalyticsService")
struct FakeAnalyticsServiceTests {

    private func dtos(_ n: Int) -> [EventDTO] {
        (0..<n).map { EventMapper.dto(from: TrackLiteEvent(name: "e\($0)")) }
    }

    @Test("failureRate 0 always succeeds and echoes the count")
    func neverFailsAtZero() async throws {
        let service = FakeAnalyticsService(failureRate: 0, latency: .zero)
        let response = try await service.upload(dtos(7))
        #expect(response.receivedCount == 7)
    }

    @Test("failureRate 1 always throws serverUnavailable")
    func alwaysFailsAtOne() async {
        let service = FakeAnalyticsService(failureRate: 1, latency: .zero)
        await #expect(throws: AnalyticsError.serverUnavailable) {
            _ = try await service.upload(dtos(3))
        }
    }

    @Test("failureRate is clamped into 0...1")
    func failureRateClamped() async throws {
        // Above-range rate clamps to 1 (always fails); below-range to 0.
        let alwaysFail = FakeAnalyticsService(failureRate: 5, latency: .zero)
        await #expect(throws: AnalyticsError.self) {
            _ = try await alwaysFail.upload(dtos(1))
        }
        let neverFail = FakeAnalyticsService(failureRate: -5, latency: .zero)
        _ = try await neverFail.upload(dtos(1))
    }
}

@Suite("Array.chunked")
struct ArrayChunkedTests {

    @Test("splits into full and partial chunks")
    func splits() {
        #expect(Array(1...10).chunked(into: 3) == [[1, 2, 3], [4, 5, 6], [7, 8, 9], [10]])
    }

    @Test("exact multiples split evenly")
    func evenSplit() {
        #expect(Array(1...6).chunked(into: 2) == [[1, 2], [3, 4], [5, 6]])
    }

    @Test("empty input yields no chunks")
    func empty() {
        #expect([Int]().chunked(into: 4).isEmpty)
    }

    @Test("non-positive size returns a single chunk rather than crashing")
    func nonPositiveSize() {
        #expect([1, 2, 3].chunked(into: 0) == [[1, 2, 3]])
    }
}
