import SwiftUI

/// Built-in tutorial. "Does not give clear directions on how to use.
/// Wish it had someway of a demo" was a standing complaint about the
/// replaced app, so the how-to lives inside the app, not on a website.
struct HelpView: View {
    @EnvironmentObject private var store: StoreManager
    @State private var showPaywall = false

    var body: some View {
        NavigationStack {
            List {
                Section("How to score a game") {
                    helpRow(step: "1",
                            title: String(localized: "Set up teams"),
                            body: String(localized: "In the Teams tab, add each team and its roster (name and jersey number). The first five players start on court."))
                    helpRow(step: "2",
                            title: String(localized: "Start the game"),
                            body: String(localized: "In the Game tab, pick the two teams, the number of periods and minutes per period, then tap Start Game."))
                    helpRow(step: "3",
                            title: String(localized: "Run the clock"),
                            body: String(localized: "Tap Start Clock / Stop Clock any time — the clock works on its own, you never need to enter a play first. Fix the time with the -1:00 / -0:10 / +0:10 / +1:00 buttons; no long press needed."))
                    helpRow(step: "4",
                            title: String(localized: "Record plays"),
                            body: String(localized: "Pick the team, tap a player, then tap the action (+2, D-Reb, Assist, Foul...). With no player selected, the stat is recorded for the team. Tap a selected player again to deselect."))
                    helpRow(step: "5",
                            title: String(localized: "Substitutions"),
                            body: String(localized: "Select a player and tap Sub In / Sub Out. On-court players collect playing time and +/-; bench players are dimmed."))
                    helpRow(step: "6",
                            title: String(localized: "Fix mistakes"),
                            body: String(localized: "Tap Undo to remove the last play, or open Play-by-play (list icon) and swipe to delete any single play. Scores and stats always recalculate from the play list."))
                    helpRow(step: "7",
                            title: String(localized: "Finish and share"),
                            body: String(localized: "Tap Finish Game. The box score is saved in History, where you can share it as text (mail, messages) or, with Pro, as a CSV file."))
                }
                Section("Good to know") {
                    Text("Everything is saved on this device after every tap, so a crash or a dead battery does not lose the game. No account, no server, works fully offline in the gym.")
                        .font(.footnote)
                    Text("Team fouls shown on the scoreboard are for the current period. A player on 4 or more fouls is highlighted in red on their chip.")
                        .font(.footnote)
                }
                Section("Pro") {
                    if store.isPro {
                        Label("Pro is unlocked. Thank you!", systemImage: "checkmark.seal.fill")
                    } else {
                        Button {
                            showPaywall = true
                        } label: {
                            Label("See HoopMate Pro", systemImage: "star.fill")
                        }
                        Text("Scoring is free forever. Pro adds unlimited teams and history, advanced stats, and CSV export — one-time purchase, no subscription.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .navigationTitle("Help")
            .sheet(isPresented: $showPaywall) {
                PaywallView()
                    .environmentObject(store)
            }
        }
    }

    private func helpRow(step: String, title: String, body: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text(step)
                .font(.headline)
                .frame(width: 28, height: 28)
                .background(Color.accentColor.opacity(0.15))
                .foregroundStyle(Color.accentColor)
                .clipShape(Circle())
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.headline)
                Text(body)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 2)
    }
}
