import SwiftUI

struct HistoryView: View {
    @EnvironmentObject private var gameStore: GameStore
    @EnvironmentObject private var store: StoreManager

    var body: some View {
        NavigationStack {
            Group {
                if gameStore.finishedGames.isEmpty {
                    ContentUnavailableView(
                        "No finished games yet",
                        systemImage: "sportscourt",
                        description: Text("Finished games and their box scores will appear here.")
                    )
                } else {
                    List {
                        ForEach(gameStore.finishedGames) { game in
                            NavigationLink {
                                GameDetailView(game: game)
                            } label: {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("\(game.homeTeamName) \(game.score(for: .home)) - \(game.score(for: .away)) \(game.awayTeamName)")
                                        .font(.headline)
                                    Text(game.date.formatted(date: .abbreviated, time: .shortened))
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                        .onDelete { offsets in
                            let games = gameStore.finishedGames
                            for offset in offsets {
                                gameStore.deleteGame(id: games[offset].id)
                            }
                        }
                    }
                }
            }
            .navigationTitle("History")
        }
    }
}

private struct GameDetailView: View {
    @EnvironmentObject private var store: StoreManager
    let game: Game

    @State private var csvURL: URL?
    @State private var showPaywall = false

    var body: some View {
        List {
            Section {
                VStack(spacing: 4) {
                    Text("\(game.homeTeamName) \(game.score(for: .home)) - \(game.score(for: .away)) \(game.awayTeamName)")
                        .font(.title3.bold())
                        .multilineTextAlignment(.center)
                    Text(game.date.formatted(date: .abbreviated, time: .shortened))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text(periodScoresText)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 4)
            }

            ForEach(TeamSide.allCases, id: \.self) { side in
                Section {
                    if game.players(for: side).isEmpty {
                        Text("No roster recorded for this team.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    } else {
                        BoxScoreHeader(advanced: store.isPro)
                        ForEach(game.players(for: side)) { player in
                            BoxScoreRow(player: player,
                                        stats: game.stats(for: player.id),
                                        advanced: store.isPro)
                        }
                        if store.isPro {
                            ForEach(game.players(for: side)) { player in
                                shootingLine(player: player)
                            }
                        }
                    }
                } header: {
                    Text(game.teamName(for: side))
                }
            }

            if !store.isPro {
                Section {
                    Button {
                        showPaywall = true
                    } label: {
                        Label("Unlock advanced stats and CSV export with Pro",
                              systemImage: "lock.fill")
                    }
                }
            }

            Section("Share") {
                ShareLink(item: BoxScoreExport.text(for: game, advanced: store.isPro)) {
                    Label("Share Box Score (Text)", systemImage: "square.and.arrow.up")
                }
                if store.isPro {
                    if let csvURL {
                        ShareLink(item: csvURL) {
                            Label("Share CSV File", systemImage: "tablecells")
                        }
                    }
                } else {
                    Button {
                        showPaywall = true
                    } label: {
                        Label("Share CSV File (Pro)", systemImage: "lock.fill")
                    }
                }
            }
        }
        .navigationTitle("Box Score")
        .onAppear {
            csvURL = writeCSVFile()
        }
        .sheet(isPresented: $showPaywall) {
            PaywallView()
                .environmentObject(store)
        }
    }

    private var periodScoresText: String {
        let periods = max(game.periodCount, game.events.map(\.period).max() ?? game.periodCount)
        var parts: [String] = []
        for period in 1...periods {
            let label: String
            if period > game.periodCount {
                label = String(localized: "OT")
            } else if game.periodCount == 2 {
                label = "H\(period)"
            } else {
                label = "Q\(period)"
            }
            parts.append("\(label) \(game.score(for: .home, period: period))-\(game.score(for: .away, period: period))")
        }
        return parts.joined(separator: " · ")
    }

    private func shootingLine(player: Player) -> some View {
        let s = game.stats(for: player.id)
        return Text(player.displayName
                    + "  FG \(s.fieldGoalsMade)/\(s.fieldGoalsAttempted) (\(Format.percent(made: s.fieldGoalsMade, attempted: s.fieldGoalsAttempted)))"
                    + "  3P \(s.threePointMade)/\(s.threePointAttempted) (\(Format.percent(made: s.threePointMade, attempted: s.threePointAttempted)))"
                    + "  FT \(s.freeThrowsMade)/\(s.freeThrowsAttempted) (\(Format.percent(made: s.freeThrowsMade, attempted: s.freeThrowsAttempted)))")
            .font(.caption)
            .foregroundStyle(.secondary)
    }

    private func writeCSVFile() -> URL? {
        let rawName = "HoopMate-\(game.homeTeamName)-vs-\(game.awayTeamName)"
        let safeName = rawName.unicodeScalars.map { scalar in
            CharacterSet.alphanumerics.contains(scalar) ? Character(scalar) : "-"
        }
        let name = String(safeName) + ".csv"
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(name)
        do {
            try BoxScoreExport.csv(for: game).write(to: url, atomically: true, encoding: .utf8)
            return url
        } catch {
            return nil
        }
    }
}
