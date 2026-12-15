import Foundation

// MARK: - Teams and players

struct Player: Identifiable, Codable, Equatable, Hashable {
    var id: UUID = UUID()
    var name: String
    var number: String

    var displayName: String {
        if number.isEmpty { return name }
        return "#\(number) \(name)"
    }
}

struct Team: Identifiable, Codable, Equatable {
    var id: UUID = UUID()
    var name: String
    var players: [Player] = []
}

enum TeamSide: String, Codable, CaseIterable {
    case home
    case away
}

enum ShotKind: String, Codable {
    case freeThrow
    case twoPoint
    case threePoint

    var points: Int {
        switch self {
        case .freeThrow: return 1
        case .twoPoint: return 2
        case .threePoint: return 3
        }
    }
}

/// One recorded play. Stats are always computed from the event list, so
/// undo and event deletion can never leave the box score inconsistent —
/// the replaced app lost whole seasons to crashes and stale totals.
struct GameEvent: Identifiable, Codable, Equatable {
    enum Kind: Codable, Equatable {
        case score(ShotKind)
        case miss(ShotKind)
        case rebound(offensive: Bool)
        case assist
        case steal
        case block
        case turnover
        case foul
        case timeout
    }

    var id: UUID = UUID()
    var kind: Kind
    var side: TeamSide
    /// nil means a team event (e.g. points or a foul not charged to a player).
    var playerID: UUID?
    var period: Int
    /// Clock remaining (seconds) when the event was recorded.
    var clockRemaining: Int
    /// On-court players of both teams at score time, for +/- calculation.
    /// Only filled for score events.
    var homeOnCourt: [UUID] = []
    var awayOnCourt: [UUID] = []
}

struct Game: Identifiable, Codable, Equatable {
    var id: UUID = UUID()
    var date: Date = Date()
    var homeTeamName: String
    var awayTeamName: String
    var homePlayers: [Player]
    var awayPlayers: [Player]
    var periodCount: Int
    var periodLengthMinutes: Int
    var currentPeriod: Int = 1
    var clockRemaining: Int
    var events: [GameEvent] = []
    var homeOnCourt: [UUID] = []
    var awayOnCourt: [UUID] = []
    /// Accumulated court seconds per player ID (uuidString key for JSON).
    var playingSeconds: [String: Int] = [:]
    var isFinished: Bool = false

    func teamName(for side: TeamSide) -> String {
        side == .home ? homeTeamName : awayTeamName
    }

    func players(for side: TeamSide) -> [Player] {
        side == .home ? homePlayers : awayPlayers
    }

    func onCourt(for side: TeamSide) -> [UUID] {
        side == .home ? homeOnCourt : awayOnCourt
    }

    func player(id: UUID) -> Player? {
        homePlayers.first(where: { $0.id == id })
            ?? awayPlayers.first(where: { $0.id == id })
    }

    func score(for side: TeamSide) -> Int {
        events.reduce(0) { total, event in
            guard event.side == side, case .score(let shot) = event.kind else { return total }
            return total + shot.points
        }
    }

    func score(for side: TeamSide, period: Int) -> Int {
        events.reduce(0) { total, event in
            guard event.side == side, event.period == period,
                  case .score(let shot) = event.kind else { return total }
            return total + shot.points
        }
    }

    func teamFouls(for side: TeamSide, period: Int) -> Int {
        events.filter { event in
            event.side == side && event.period == period && event.kind == .foul
        }.count
    }

    func timeouts(for side: TeamSide) -> Int {
        events.filter { $0.side == side && $0.kind == .timeout }.count
    }

    func stats(for playerID: UUID) -> PlayerStats {
        var stats = PlayerStats()
        for event in events {
            if case .score(let shot) = event.kind {
                // +/- from the on-court snapshot stored on the score event.
                let homeScored = event.side == .home
                if event.homeOnCourt.contains(playerID) {
                    stats.plusMinus += homeScored ? shot.points : -shot.points
                }
                if event.awayOnCourt.contains(playerID) {
                    stats.plusMinus += homeScored ? -shot.points : shot.points
                }
            }
            guard event.playerID == playerID else { continue }
            switch event.kind {
            case .score(let shot):
                stats.points += shot.points
                switch shot {
                case .freeThrow:
                    stats.freeThrowsMade += 1
                    stats.freeThrowsAttempted += 1
                case .twoPoint:
                    stats.twoPointMade += 1
                    stats.twoPointAttempted += 1
                case .threePoint:
                    stats.threePointMade += 1
                    stats.threePointAttempted += 1
                }
            case .miss(let shot):
                switch shot {
                case .freeThrow: stats.freeThrowsAttempted += 1
                case .twoPoint: stats.twoPointAttempted += 1
                case .threePoint: stats.threePointAttempted += 1
                }
            case .rebound(let offensive):
                if offensive {
                    stats.offensiveRebounds += 1
                } else {
                    stats.defensiveRebounds += 1
                }
            case .assist: stats.assists += 1
            case .steal: stats.steals += 1
            case .block: stats.blocks += 1
            case .turnover: stats.turnovers += 1
            case .foul: stats.fouls += 1
            case .timeout: break
            }
        }
        stats.playingSeconds = playingSeconds[playerID.uuidString] ?? 0
        return stats
    }
}

struct PlayerStats: Equatable {
    var points = 0
    var fouls = 0
    var offensiveRebounds = 0
    var defensiveRebounds = 0
    var assists = 0
    var steals = 0
    var blocks = 0
    var turnovers = 0
    var freeThrowsMade = 0
    var freeThrowsAttempted = 0
    var twoPointMade = 0
    var twoPointAttempted = 0
    var threePointMade = 0
    var threePointAttempted = 0
    var plusMinus = 0
    var playingSeconds = 0

    var rebounds: Int { offensiveRebounds + defensiveRebounds }
    var fieldGoalsMade: Int { twoPointMade + threePointMade }
    var fieldGoalsAttempted: Int { twoPointAttempted + threePointAttempted }
}

// MARK: - Formatting helpers (pure functions, no store access)

enum Format {
    static func clock(_ seconds: Int) -> String {
        let clamped = max(0, seconds)
        return String(format: "%d:%02d", clamped / 60, clamped % 60)
    }

    static func minutes(_ seconds: Int) -> String {
        String(format: "%d:%02d", seconds / 60, seconds % 60)
    }

    static func percent(made: Int, attempted: Int) -> String {
        guard attempted > 0 else { return "-" }
        let value = Double(made) / Double(attempted) * 100
        return String(format: "%.0f%%", value)
    }

    static func signed(_ value: Int) -> String {
        value > 0 ? "+\(value)" : "\(value)"
    }
}

// MARK: - Export

enum BoxScoreExport {
    /// Plain-text box score for the share sheet (mail, messages, notes).
    /// The replaced app's built-in email export broke ("email not set up")
    /// and crashed on export; the system share sheet avoids both.
    static func text(for game: Game, advanced: Bool) -> String {
        var lines: [String] = []
        lines.append("\(game.homeTeamName) \(game.score(for: .home)) - \(game.score(for: .away)) \(game.awayTeamName)")
        lines.append(game.date.formatted(date: .abbreviated, time: .shortened))
        lines.append("")
        for side in TeamSide.allCases {
            lines.append(game.teamName(for: side))
            for player in game.players(for: side) {
                let s = game.stats(for: player.id)
                var line = "\(player.displayName): \(s.points) PTS, \(s.rebounds) REB, \(s.assists) AST, \(s.fouls) PF"
                if advanced {
                    line += ", \(s.steals) STL, \(s.blocks) BLK, \(s.turnovers) TO"
                    line += ", FG \(s.fieldGoalsMade)/\(s.fieldGoalsAttempted)"
                    line += ", 3P \(s.threePointMade)/\(s.threePointAttempted)"
                    line += ", FT \(s.freeThrowsMade)/\(s.freeThrowsAttempted)"
                    line += ", +/- \(Format.signed(s.plusMinus))"
                    line += ", MIN \(Format.minutes(s.playingSeconds))"
                }
                lines.append(line)
            }
            lines.append("")
        }
        return lines.joined(separator: "\n")
    }

    static func csv(for game: Game) -> String {
        var rows: [String] = []
        rows.append("Team,Number,Name,PTS,PF,OREB,DREB,REB,AST,STL,BLK,TO,FGM,FGA,FG%,3PM,3PA,3P%,FTM,FTA,FT%,+/-,MIN")
        for side in TeamSide.allCases {
            for player in game.players(for: side) {
                let s = game.stats(for: player.id)
                let fields: [String] = [
                    csvField(game.teamName(for: side)),
                    csvField(player.number),
                    csvField(player.name),
                    "\(s.points)", "\(s.fouls)",
                    "\(s.offensiveRebounds)", "\(s.defensiveRebounds)", "\(s.rebounds)",
                    "\(s.assists)", "\(s.steals)", "\(s.blocks)", "\(s.turnovers)",
                    "\(s.fieldGoalsMade)", "\(s.fieldGoalsAttempted)",
                    Format.percent(made: s.fieldGoalsMade, attempted: s.fieldGoalsAttempted),
                    "\(s.threePointMade)", "\(s.threePointAttempted)",
                    Format.percent(made: s.threePointMade, attempted: s.threePointAttempted),
                    "\(s.freeThrowsMade)", "\(s.freeThrowsAttempted)",
                    Format.percent(made: s.freeThrowsMade, attempted: s.freeThrowsAttempted),
                    Format.signed(s.plusMinus),
                    Format.minutes(s.playingSeconds)
                ]
                rows.append(fields.joined(separator: ","))
            }
        }
        return rows.joined(separator: "\n") + "\n"
    }

    private static func csvField(_ value: String) -> String {
        if value.contains(",") || value.contains("\"") || value.contains("\n") {
            return "\"" + value.replacingOccurrences(of: "\"", with: "\"\"") + "\""
        }
        return value
    }
}
