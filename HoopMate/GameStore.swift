import Foundation
import Combine

/// All app data, persisted as one JSON file in Documents and saved after
/// every change. The replaced app froze during setup and lost seasons of
/// data in crashes; here a crash can cost at most the last tap.
@MainActor
final class GameStore: ObservableObject {
    @Published private(set) var teams: [Team] = []
    @Published private(set) var games: [Game] = []
    @Published private(set) var activeGameID: UUID?
    @Published var isClockRunning = false

    private struct SavedData: Codable {
        var teams: [Team]
        var games: [Game]
        var activeGameID: UUID?
    }

    private var fileURL: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("hoopmate-data.json")
    }

    init() {
        load()
    }

    var activeGame: Game? {
        guard let activeGameID else { return nil }
        return games.first(where: { $0.id == activeGameID && !$0.isFinished })
    }

    var finishedGames: [Game] {
        games.filter { $0.isFinished }.sorted { $0.date > $1.date }
    }

    // MARK: - Teams

    func addTeam(name: String) {
        teams.append(Team(name: name))
        save()
    }

    func updateTeam(_ team: Team) {
        guard let index = teams.firstIndex(where: { $0.id == team.id }) else { return }
        teams[index] = team
        save()
    }

    func deleteTeams(at offsets: IndexSet) {
        teams.remove(atOffsets: offsets)
        save()
    }

    // MARK: - Game lifecycle

    func startGame(home: Team, away: Team, periodCount: Int, periodLengthMinutes: Int) {
        // Same team on both sides (scrimmage, or only one saved team):
        // give the away copy fresh player IDs so stats don't merge.
        var awayPlayers = away.players
        if home.id == away.id {
            awayPlayers = away.players.map { Player(name: $0.name, number: $0.number) }
        }
        var game = Game(
            homeTeamName: home.name,
            awayTeamName: away.name,
            homePlayers: home.players,
            awayPlayers: awayPlayers,
            periodCount: periodCount,
            periodLengthMinutes: periodLengthMinutes,
            clockRemaining: periodLengthMinutes * 60
        )
        // First five players start on court; the coach can change this
        // with one tap per player on the game screen.
        game.homeOnCourt = Array(home.players.prefix(5).map(\.id))
        game.awayOnCourt = Array(awayPlayers.prefix(5).map(\.id))
        games.append(game)
        activeGameID = game.id
        isClockRunning = false
        save()
    }

    func finishActiveGame() {
        guard let activeGameID,
              let index = games.firstIndex(where: { $0.id == activeGameID }) else { return }
        games[index].isFinished = true
        self.activeGameID = nil
        isClockRunning = false
        save()
    }

    func discardActiveGame() {
        guard let activeGameID else { return }
        games.removeAll { $0.id == activeGameID }
        self.activeGameID = nil
        isClockRunning = false
        save()
    }

    func deleteGame(id: UUID) {
        games.removeAll { $0.id == id }
        if activeGameID == id { activeGameID = nil }
        save()
    }

    /// Free plan keeps the most recent finished games only. Called after a
    /// game finishes so history never grows past the free limit unnoticed.
    func trimHistory(limit: Int?) {
        guard let limit else { return }
        let finished = finishedGames
        guard finished.count > limit else { return }
        let removeIDs = Set(finished.dropFirst(limit).map(\.id))
        games.removeAll { removeIDs.contains($0.id) }
        save()
    }

    // MARK: - Recording

    func record(kind: GameEvent.Kind, side: TeamSide, playerID: UUID?) {
        mutateActiveGame { game in
            var event = GameEvent(
                kind: kind,
                side: side,
                playerID: playerID,
                period: game.currentPeriod,
                clockRemaining: game.clockRemaining
            )
            if case .score = kind {
                event.homeOnCourt = game.homeOnCourt
                event.awayOnCourt = game.awayOnCourt
            }
            game.events.append(event)
        }
    }

    func undoLastEvent() {
        mutateActiveGame { game in
            _ = game.events.popLast()
        }
    }

    func deleteEvent(id: UUID) {
        mutateActiveGame { game in
            game.events.removeAll { $0.id == id }
        }
    }

    func toggleOnCourt(playerID: UUID, side: TeamSide) {
        mutateActiveGame { game in
            if side == .home {
                if game.homeOnCourt.contains(playerID) {
                    game.homeOnCourt.removeAll { $0 == playerID }
                } else if game.homeOnCourt.count < 5 {
                    game.homeOnCourt.append(playerID)
                }
            } else {
                if game.awayOnCourt.contains(playerID) {
                    game.awayOnCourt.removeAll { $0 == playerID }
                } else if game.awayOnCourt.count < 5 {
                    game.awayOnCourt.append(playerID)
                }
            }
        }
    }

    // MARK: - Clock
    // The clock is fully independent of play entry. The replaced app could
    // not start or stop the clock without entering a play, and adjusting it
    // required a long press — both are headline complaints fixed here.

    func toggleClock() {
        guard activeGame != nil else { return }
        isClockRunning.toggle()
        if !isClockRunning { save() }
    }

    func adjustClock(bySeconds delta: Int) {
        mutateActiveGame { game in
            let periodSeconds = game.periodLengthMinutes * 60
            game.clockRemaining = min(periodSeconds, max(0, game.clockRemaining + delta))
        }
    }

    func setPeriod(_ period: Int) {
        isClockRunning = false
        mutateActiveGame { game in
            game.currentPeriod = period
            game.clockRemaining = game.periodLengthMinutes * 60
        }
    }

    /// Called once per second by the game screen while it is visible.
    /// Returns true when the clock just reached zero (buzzer moment).
    func tickClock() -> Bool {
        guard isClockRunning, let game = activeGame, game.clockRemaining > 0 else {
            return false
        }
        var reachedZero = false
        // Save every tick: the JSON is small, and a crash or dead battery
        // mid-game must not lose clock position or playing time.
        mutateActiveGame { game in
            game.clockRemaining -= 1
            for playerID in game.homeOnCourt + game.awayOnCourt {
                game.playingSeconds[playerID.uuidString, default: 0] += 1
            }
            reachedZero = game.clockRemaining == 0
        }
        if reachedZero {
            isClockRunning = false
        }
        return reachedZero
    }

    // MARK: - Persistence

    private func mutateActiveGame(saveAfter: Bool = true, _ change: (inout Game) -> Void) {
        guard let activeGameID,
              let index = games.firstIndex(where: { $0.id == activeGameID }) else { return }
        change(&games[index])
        if saveAfter { save() }
    }

    private func save() {
        let data = SavedData(teams: teams, games: games, activeGameID: activeGameID)
        do {
            let encoded = try JSONEncoder().encode(data)
            try encoded.write(to: fileURL, options: .atomic)
        } catch {
            // Keep the app usable even if a save fails; data stays in memory.
        }
    }

    private func load() {
        guard let raw = try? Data(contentsOf: fileURL),
              let decoded = try? JSONDecoder().decode(SavedData.self, from: raw) else {
            return
        }
        teams = decoded.teams
        games = decoded.games
        activeGameID = decoded.activeGameID
    }
}
