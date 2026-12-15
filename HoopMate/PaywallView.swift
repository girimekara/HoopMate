import SwiftUI

struct PaywallView: View {
    @EnvironmentObject private var store: StoreManager
    @Environment(\.dismiss) private var dismiss

    private let features: [(icon: String, text: String)] = [
        ("person.3.fill", String(localized: "Save unlimited teams (free plan: 2)")),
        ("clock.arrow.circlepath", String(localized: "Keep unlimited game history (free plan: 5 games)")),
        ("chart.bar.fill", String(localized: "Advanced stats: shooting splits, steals, blocks, +/-, minutes")),
        ("tablecells", String(localized: "Export box scores as CSV files"))
    ]

    var body: some View {
        NavigationStack {
            List {
                Section {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("HoopMate Pro")
                            .font(.title2.bold())
                        Text("One-time purchase. No subscription, ever.")
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 4)
                }
                Section("Everything in Pro") {
                    ForEach(features, id: \.text) { feature in
                        Label(feature.text, systemImage: feature.icon)
                    }
                }
                Section {
                    Button {
                        Task { await store.purchase() }
                    } label: {
                        HStack {
                            Text("Unlock Pro")
                            Spacer()
                            Text(store.product?.displayPrice ?? "$4.99")
                                .bold()
                        }
                    }
                    Button("Restore Purchase") {
                        Task { await store.restorePurchases() }
                    }
                    if let message = store.purchaseMessage {
                        Text(message)
                            .font(.footnote)
                            .foregroundStyle(.red)
                    }
                }
                Section {
                    Text("Scoring a game stays free forever — every stat can be recorded without paying. Pro adds storage and deeper statistics.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Pro")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
            .onChange(of: store.isPro) { _, isPro in
                if isPro { dismiss() }
            }
        }
    }
}
