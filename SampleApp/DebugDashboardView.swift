//
//  DebugDashboardView.swift
//  SampleApp
//
//  Created by BitFuse on 06/08/2026.
//

import SwiftUI
import TrackLite

/// Placeholder debug dashboard for the TrackLite SDK.
///
/// Phase 1 renders the full layout and wires every control to the public API,
/// but the counts are placeholders — the SDK does not yet expose queryable
/// statistics. Phase 5 replaces these zeros with real, live values.
struct DebugDashboardView: View {

    @State private var model = DashboardModel()

    private let columns = [GridItem(.flexible()), GridItem(.flexible())]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    phaseBanner

                    statsSection

                    identitySection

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
        }
    }

    // MARK: - Sections

    private var phaseBanner: some View {
        Label(
            "Phase 4 · Failed uploads retry with exponential backoff; uploads pause offline and drain on reconnect; background flush runs via BGTaskScheduler. Live stats arrive in Phase 5.",
            systemImage: "info.circle"
        )
        .font(.footnote)
        .foregroundStyle(.secondary)
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.quaternary, in: RoundedRectangle(cornerRadius: 12))
    }

    private var statsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Event Queue").font(.headline)
            LazyVGrid(columns: columns, spacing: 12) {
                StatCard(title: "Total", value: model.totalTracked, tint: .blue)
                StatCard(title: "Pending", value: 0, tint: .orange)
                StatCard(title: "Sending", value: 0, tint: .purple)
                StatCard(title: "Sent", value: 0, tint: .green)
                StatCard(title: "Failed", value: 0, tint: .red)
            }
            HStack {
                Text("Last upload")
                Spacer()
                Text("—").foregroundStyle(.secondary)
            }
            .font(.subheadline)
            .padding(.top, 4)
        }
    }

    private var identitySection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("User Identity").font(.headline)
            HStack {
                Text("Current user")
                Spacer()
                Text(model.currentUserId ?? "anonymous")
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
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(tint.opacity(0.12), in: RoundedRectangle(cornerRadius: 12))
    }
}

#Preview {
    DebugDashboardView()
}
