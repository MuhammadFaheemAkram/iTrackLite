//
//  DebugDashboardView.swift
//  SampleApp
//
//  Created by BitFuse on 06/08/2026.
//

import SwiftUI
import TrackLite

/// Debug dashboard for the TrackLite SDK.
///
/// Everything shown here is read from the SDK's public `statistics()` surface,
/// polled once a second. The demo controls drive `TrackLite.Debug` to force the
/// network offline or change the fake server's failure rate.
struct DebugDashboardView: View {

    @State private var model = DashboardModel()

    private let columns = [GridItem(.flexible()), GridItem(.flexible())]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    connectivityBanner
                    statsSection
                    identitySection
                    demoControlsSection
                    demoEventsSection
                }
                .padding()
            }
            .navigationTitle("TrackLite")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button("Flush", systemImage: "arrow.up.circle") {
                        model.flush()
                    }
                }
            }
            .task { await model.pollStatistics() }
        }
    }

    // MARK: - Sections

    private var connectivityBanner: some View {
        HStack {
            Label(
                model.stats.isOnline ? "Online" : "Offline",
                systemImage: model.stats.isOnline ? "wifi" : "wifi.slash"
            )
            .foregroundStyle(model.stats.isOnline ? .green : .orange)
            Spacer()
            Text("Last upload \(lastUploadText)")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .font(.subheadline.weight(.medium))
        .padding(12)
        .frame(maxWidth: .infinity)
        .background(.quaternary, in: RoundedRectangle(cornerRadius: 12))
    }

    private var statsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Event Queue").font(.headline)
                Spacer()
                Text("\(model.stats.total) total")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            LazyVGrid(columns: columns, spacing: 12) {
                StatCard(title: "Pending", value: model.stats.count(.pending), tint: .orange)
                StatCard(title: "Sending", value: model.stats.count(.sending), tint: .purple)
                StatCard(title: "Sent", value: model.stats.count(.sent), tint: .green)
                StatCard(title: "Failed", value: model.stats.count(.failed), tint: .red)
            }
        }
    }

    private var identitySection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("User Identity").font(.headline)
            HStack {
                Text("Current user")
                Spacer()
                Text(model.stats.currentUserId ?? "anonymous")
                    .foregroundStyle(.secondary)
                    .monospaced()
            }
            .font(.subheadline)
            HStack(spacing: 12) {
                Button("Set user") { model.setUser() }
                    .buttonStyle(.borderedProminent)
                Button("Clear user") { model.clearUser() }
                    .buttonStyle(.bordered)
            }
        }
    }

    private var demoControlsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Demo Controls").font(.headline)

            Toggle(isOn: Binding(
                get: { model.simulatedOnline },
                set: { model.setSimulatedOnline($0) }
            )) {
                Label("Network online", systemImage: "network")
            }

            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Label("Failure rate", systemImage: "exclamationmark.triangle")
                    Spacer()
                    Text(model.failureRate, format: .percent.precision(.fractionLength(0)))
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                }
                Slider(
                    value: Binding(
                        get: { model.failureRate },
                        set: { model.setFailureRate($0) }
                    ),
                    in: 0...1,
                    step: 0.1
                )
            }
            .font(.subheadline)
        }
    }

    private var demoEventsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Demo Events").font(.headline)
            Button {
                model.trackScreenOpened()
            } label: {
                Label("Track screen_opened", systemImage: "rectangle.on.rectangle")
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            Button {
                model.trackButtonClicked()
            } label: {
                Label("Track button_clicked", systemImage: "hand.tap")
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            Button {
                model.trackPurchase()
            } label: {
                Label("Track purchase (with properties)", systemImage: "cart")
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .buttonStyle(.bordered)
    }

    private var lastUploadText: String {
        guard let date = model.stats.lastUploadAt else { return "—" }
        return date.formatted(date: .omitted, time: .standard)
    }
}

/// Compact metric tile used across the dashboard grid.
private struct StatCard: View {
    let title: String
    let value: Int
    let tint: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title.uppercased())
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.secondary)
            Text("\(value)")
                .font(.title.bold())
                .foregroundStyle(tint)
                .contentTransition(.numericText())
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(tint.opacity(0.12), in: RoundedRectangle(cornerRadius: 12))
    }
}

#Preview {
    DebugDashboardView()
}
