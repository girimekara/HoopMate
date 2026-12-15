import SwiftUI
import Combine
import AudioToolbox
import UIKit

struct GameView: View {
    @EnvironmentObject private var gameStore: GameStore
    @EnvironmentObject private var store: StoreManager

    var body: some View {
        NavigationStack {
            Group {
                if let game = gameStore.activeGame {
                    LiveGameView(game: game)
                } else {
                    GameSetupView()
                }
            }
            .navigationTitle("Game")
        }
    }
}

// MARK: - Setup

private struct GameSetupView: View {
    @EnvironmentObject private var gameStore: GameStore

    @State private var homeTeamID: UUID?
    @State private var awayTeamID: UUID?
    @State private var homeName = ""
    @State private var awayName = ""
    @State private var periodCount = 4
    @State private var periodMinutes = 8

    var body: some View {
        Form {
            if gameStore.teams.isEmpty {
                Section {
                    Text("Add teams with rosters in the Teams tab to track player stats, or start a quick game with names only.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                Section("Teams") {
                    TextField("Home team", text: $homeName)
                    TextField("Away team", text: $awayName)
                }
            } else {
                Section("Teams") {
                    Picker("Home", selection: $homeTeamID) {
                        ForEach(gameStore.teams) { team in
                            Text(team.name).tag(Optional(team.id))
                        }
                    }
                    Picker("Away", selection: $awayTeamID) {
                        ForEach(gameStore.teams) { team in
                            Text(team.name).tag(Optional(team.id))
                        }
                    }
                }
            }
            Section("Periods") {
                Picker("Number of periods", selection: $periodCount) {
                    Text("2 halves").tag(2)
                    Text("4 quarters").tag(4)
                }
                Stepper(value: $periodMinutes, in: 1...20) {
                    HStack {
                        Text("Minutes per period")
                        Spacer()
                        Text("\(periodMinutes)")
                            .foregroundStyle(.secondary)
                    }
                }
            }
            Section {
                Button {
                    startGame()
                } label: {
                    Text("Start Game")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                }
                .disabled(!canStart)
            }
        }
        .onAppear {
            if homeTeamID == nil { homeTeamID = gameStore.teams.first?.id }
            if awayTeamID == nil {
                awayTeamID = gameStore.teams.dropFirst().first?.id ?? gameStore.teams.first?.id
            }
        }
    }

    private var canStart: Bool {
        if gameStore.teams.isEmpty {
            return !homeName.trimmingCharacters(in: .whitespaces).isEmpty
                && !awayName.trimmingCharacters(in: .whitespaces).isEmpty
        }
        guard let homeTeamID, let awayTeamID else { return false }
        return gameStore.teams.contains(where: { $0.id == homeTeamID })
            && gameStore.teams.contains(where: { $0.id == awayTeamID })
    }

    private func startGame() {
        if gameStore.teams.isEmpty {
            let home = Team(name: homeName.trimmingCharacters(in: .whitespaces))
            let away = Team(name: awayName.trimmingCharacters(in: .whitespaces))
            gameStore.startGame(home: home, away: away,
                                periodCount: periodCount,
                                periodLengthMinutes: periodMinutes)
        } else {
            guard let home = gameStore.teams.first(where: { $0.id == homeTeamID }),
                  let away = gameStore.teams.first(where: { $0.id == awayTeamID }) else { return }
            gameStore.startGame(home: home, away: away,
                                periodCount: periodCount,
                                periodLengthMinutes: periodMinutes)
        }
    }
}

// MARK: - Live game

private struct LiveGameView: View {
    @EnvironmentObject private var gameStore: GameStore
    @EnvironmentObject private var store: StoreManager
    let game: Game

    @State private var selectedSide: TeamSide = .home
    @State private var selectedPlayerID: UUID?
    @State private var showPlayByPlay = false
    @State private var showFinishConfirm = false
    @State private var showDiscardConfirm = false

    private let timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                scoreboard
                clockControls
                teamPicker
                playerChips
                actionGrid
                lastEvents
                finishButtons
            }
            .padding()
        }
        .onReceive(timer) { _ in
            if gameStore.tickClock() {
                AudioServicesPlaySystemSound(1005)
                UINotificationFeedbackGenerator().notificationOccurred(.warning)
            }
        }
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    showPlayByPlay = true
                } label: {
                    Label("Play-by-play", systemImage: "list.bullet")
                }
            }
        }
        .sheet(isPresented: $showPlayByPlay) {
            PlayByPlayView(game: game)
                .environmentObject(gameStore)
        }
        .confirmationDialog("Finish this game?", isPresented: $showFinishConfirm, titleVisibility: .visible) {
            Button("Finish Game") {
                gameStore.finishActiveGame()
                gameStore.trimHistory(limit: UnlockLimits.historyLimit(isPro: store.isPro))
            }
            Button("Cancel", role: .cancel) {}
        }
        .confirmationDialog("Discard this game? Recorded stats will be deleted.",
                            isPresented: $showDiscardConfirm, titleVisibility: .visible) {
            Button("Discard Game", role: .destructive) {
                gameStore.discardActiveGame()
            }
            Button("Cancel", role: .cancel) {}
        }
    }

    // MARK: Scoreboard and clock

    private var scoreboard: some View {
        HStack(alignment: .top, spacing: 12) {
            teamScore(side: .home)
            VStack(spacing: 2) {
                Text(periodLabel)
                    .font(.subheadline.bold())
                    .foregroundStyle(.secondary)
                Text(Format.clock(game.clockRemaining))
                    .font(.system(size: 44, weight: .bold, design: .monospaced))
                    .foregroundStyle(game.clockRemaining == 0 ? Color.red : Color.primary)
            }
            .frame(minWidth: 120)
            teamScore(side: .away)
        }
    }

    private func teamScore(side: TeamSide) -> some View {
        VStack(spacing: 2) {
            Text(game.teamName(for: side))
                .font(.headline)
                .lineLimit(1)
            Text("\(game.score(for: side))")
                .font(.system(size: 44, weight: .bold))
                .monospacedDigit()
            Text(String(localized: "Team fouls") + ": \(game.teamFouls(for: side, period: game.currentPeriod))")
                .font(.caption)
                .foregroundStyle(game.teamFouls(for: side, period: game.currentPeriod) >= 5
                                 ? Color.red : Color.secondary)
            Text(String(localized: "Timeouts") + ": \(game.timeouts(for: side))")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }

    private var periodLabel: String {
        if game.currentPeriod > game.periodCount {
            return String(localized: "Overtime")
        }
        if game.periodCount == 2 {
            return String(localized: "Half") + " \(game.currentPeriod)"
        }
        return String(localized: "Quarter") + " \(game.currentPeriod)"
    }

    /// The clock runs independently of play entry, and adjusting it is
    /// plain buttons — no long press. Both were headline complaints
    /// about the replaced app.
    private var clockControls: some View {
        VStack(spacing: 8) {
            Button {
                gameStore.toggleClock()
            } label: {
                Label(gameStore.isClockRunning ? String(localized: "Stop Clock") : String(localized: "Start Clock"),
                      systemImage: gameStore.isClockRunning ? "pause.fill" : "play.fill")
                    .font(.headline)
                    .frame(maxWidth: .infinity, minHeight: 52)
            }
            .buttonStyle(.borderedProminent)
            HStack(spacing: 8) {
                adjustButton("-1:00", delta: -60)
                adjustButton("-0:10", delta: -10)
                adjustButton("+0:10", delta: 10)
                adjustButton("+1:00", delta: 60)
            }
            HStack(spacing: 8) {
                Button {
                    gameStore.setPeriod(max(1, game.currentPeriod - 1))
                } label: {
                    Label("Prev Period", systemImage: "chevron.left")
                        .frame(maxWidth: .infinity, minHeight: 40)
                }
                .buttonStyle(.bordered)
                .disabled(game.currentPeriod <= 1)
                Button {
                    gameStore.setPeriod(game.currentPeriod + 1)
                } label: {
                    Label(game.currentPeriod >= game.periodCount ? String(localized: "Overtime") : String(localized: "Next Period"),
                          systemImage: "chevron.right")
                        .frame(maxWidth: .infinity, minHeight: 40)
                }
                .buttonStyle(.bordered)
            }
        }
    }

    private func adjustButton(_ title: String, delta: Int) -> some View {
        Button(title) {
            gameStore.adjustClock(bySeconds: delta)
        }
        .buttonStyle(.bordered)
        .frame(maxWidth: .infinity, minHeight: 40)
    }

    // MARK: Player selection

    private var teamPicker: some View {
        Picker("Team", selection: $selectedSide) {
            Text(game.homeTeamName).tag(TeamSide.home)
            Text(game.awayTeamName).tag(TeamSide.away)
        }
        .pickerStyle(.segmented)
        .onChange(of: selectedSide) { _, _ in
            selectedPlayerID = nil
        }
    }

    private var playerChips: some View {
        VStack(alignment: .leading, spacing: 6) {
            if game.players(for: selectedSide).isEmpty {
                Text("No roster for this team — stats are recorded as team totals. Add players in the Teams tab for player stats.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(game.players(for: selectedSide)) { player in
                            let stats = game.stats(for: player.id)
                            PlayerChip(
                                player: player,
                                fouls: stats.fouls,
                                points: stats.points,
                                isOnCourt: game.onCourt(for: selectedSide).contains(player.id),
                                isSelected: selectedPlayerID == player.id
                            ) {
                                selectedPlayerID = selectedPlayerID == player.id ? nil : player.id
                            }
                        }
                    }
                    .padding(.vertical, 2)
                }
                HStack {
                    Text(selectedPlayerText)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    Spacer()
                    if let selectedPlayerID {
                        Button(game.onCourt(for: selectedSide).contains(selectedPlayerID)
                               ? String(localized: "Sub Out") : String(localized: "Sub In")) {
                            gameStore.toggleOnCourt(playerID: selectedPlayerID, side: selectedSide)
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    }
                }
            }
        }
    }

    private var selectedPlayerText: String {
        if let selectedPlayerID, let player = game.player(id: selectedPlayerID) {
            return String(localized: "Recording for") + " " + player.displayName
        }
        return String(localized: "Recording for the team (tap a player to select)")
    }

    // MARK: Actions

    private var actionGrid: some View {
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                ActionButton(title: "+1", tint: .green) { record(.score(.freeThrow)) }
                ActionButton(title: "+2", tint: .green) { record(.score(.twoPoint)) }
                ActionButton(title: "+3", tint: .green) { record(.score(.threePoint)) }
            }
            HStack(spacing: 8) {
                ActionButton(title: String(localized: "Miss FT"), tint: .gray) { record(.miss(.freeThrow)) }
                ActionButton(title: String(localized: "Miss 2"), tint: .gray) { record(.miss(.twoPoint)) }
                ActionButton(title: String(localized: "Miss 3"), tint: .gray) { record(.miss(.threePoint)) }
            }
            HStack(spacing: 8) {
                ActionButton(title: String(localized: "O-Reb"), tint: .blue) { record(.rebound(offensive: true)) }
                ActionButton(title: String(localized: "D-Reb"), tint: .blue) { record(.rebound(offensive: false)) }
                ActionButton(title: String(localized: "Assist"), tint: .blue) { record(.assist) }
            }
            HStack(spacing: 8) {
                ActionButton(title: String(localized: "Steal"), tint: .purple) { record(.steal) }
                ActionButton(title: String(localized: "Block"), tint: .purple) { record(.block) }
                ActionButton(title: String(localized: "Turnover"), tint: .orange) { record(.turnover) }
            }
            HStack(spacing: 8) {
                ActionButton(title: String(localized: "Foul"), tint: .red) { record(.foul) }
                ActionButton(title: String(localized: "Timeout"), tint: .indigo) {
                    gameStore.record(kind: .timeout, side: selectedSide, playerID: nil)
                }
                ActionButton(title: String(localized: "Undo"), systemImage: "arrow.uturn.backward", tint: .secondary) {
                    gameStore.undoLastEvent()
                }
            }
        }
    }

    private func record(_ kind: GameEvent.Kind) {
        gameStore.record(kind: kind, side: selectedSide, playerID: selectedPlayerID)
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    // MARK: Events and finish

    private var lastEvents: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Recent plays")
                .font(.subheadline.bold())
                .foregroundStyle(.secondary)
            if game.events.isEmpty {
                Text("No plays recorded yet.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(Array(game.events.suffix(5).reversed())) { event in
                    Text(EventText.describe(event, game: game))
                        .font(.footnote)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var finishButtons: some View {
        VStack(spacing: 8) {
            Button {
                showFinishConfirm = true
            } label: {
                Text("Finish Game")
                    .font(.headline)
                    .frame(maxWidth: .infinity, minHeight: 50)
            }
            .buttonStyle(.borderedProminent)
            Button(role: .destructive) {
                showDiscardConfirm = true
            } label: {
                Text("Discard Game")
                    .frame(maxWidth: .infinity, minHeight: 40)
            }
            .buttonStyle(.bordered)
        }
    }
}

// MARK: - Play-by-play

private struct PlayByPlayView: View {
    @EnvironmentObject private var gameStore: GameStore
    @Environment(\.dismiss) private var dismiss
    let game: Game

    /// Always read the live game from the store so deletions show up
    /// immediately instead of leaving stale rows on screen.
    private var currentGame: Game {
        gameStore.activeGame ?? game
    }

    var body: some View {
        NavigationStack {
            List {
                if currentGame.events.isEmpty {
                    Text("No plays recorded yet.")
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(Array(currentGame.events.reversed())) { event in
                        Text(EventText.describe(event, game: currentGame))
                            .font(.subheadline)
                    }
                    .onDelete { offsets in
                        let reversed = Array(currentGame.events.reversed())
                        for offset in offsets {
                            gameStore.deleteEvent(id: reversed[offset].id)
                        }
                    }
                }
            }
            .navigationTitle("Play-by-play")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
        }
    }
}

// MARK: - Event text

enum EventText {
    static func describe(_ event: GameEvent, game: Game) -> String {
        let period: String
        if event.period > game.periodCount {
            period = String(localized: "OT")
        } else if game.periodCount == 2 {
            period = "H\(event.period)"
        } else {
            period = "Q\(event.period)"
        }
        let who: String
        if let playerID = event.playerID, let player = game.player(id: playerID) {
            who = player.displayName
        } else {
            who = game.teamName(for: event.side)
        }
        return "\(period) \(Format.clock(event.clockRemaining)) · \(who) \(kindLabel(event.kind))"
    }

    static func kindLabel(_ kind: GameEvent.Kind) -> String {
        switch kind {
        case .score(.freeThrow): return String(localized: "free throw made")
        case .score(.twoPoint): return String(localized: "2-point shot made")
        case .score(.threePoint): return String(localized: "3-point shot made")
        case .miss(.freeThrow): return String(localized: "free throw missed")
        case .miss(.twoPoint): return String(localized: "2-point shot missed")
        case .miss(.threePoint): return String(localized: "3-point shot missed")
        case .rebound(let offensive):
            return offensive
                ? String(localized: "offensive rebound")
                : String(localized: "defensive rebound")
        case .assist: return String(localized: "assist")
        case .steal: return String(localized: "steal")
        case .block: return String(localized: "block")
        case .turnover: return String(localized: "turnover")
        case .foul: return String(localized: "foul")
        case .timeout: return String(localized: "timeout")
        }
    }
}
