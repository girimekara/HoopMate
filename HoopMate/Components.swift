import SwiftUI

/// Large courtside action button. Big tap targets are the point:
/// the replaced app's bottom row of buttons stopped responding on
/// newer phones, and small controls are unusable during a game.
struct ActionButton: View {
    let title: String
    var systemImage: String?
    var tint: Color = .accentColor
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 2) {
                if let systemImage {
                    Image(systemName: systemImage)
                        .font(.body)
                }
                Text(title)
                    .font(.subheadline.bold())
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .frame(maxWidth: .infinity, minHeight: 56)
            .background(tint.opacity(0.15))
            .foregroundStyle(tint)
            .clipShape(RoundedRectangle(cornerRadius: 12))
        }
        .buttonStyle(.plain)
    }
}

/// Player selector chip. On-court players are filled, bench players are
/// outlined. Personal fouls are always visible (a JP reviewer asked for
/// fouls to be easier to see); a player on 4+ fouls turns red.
struct PlayerChip: View {
    let player: Player
    let fouls: Int
    let points: Int
    let isOnCourt: Bool
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 1) {
                Text(player.number.isEmpty ? player.name : "#\(player.number)")
                    .font(.headline)
                    .lineLimit(1)
                if !player.number.isEmpty {
                    Text(player.name)
                        .font(.caption2)
                        .lineLimit(1)
                }
                Text("\(points) PTS · \(fouls) PF")
                    .font(.caption2)
                    .foregroundStyle(fouls >= 4 ? Color.red : Color.secondary)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .frame(minWidth: 76)
            .background(isSelected ? Color.accentColor.opacity(0.25) : Color.clear)
            .overlay(
                RoundedRectangle(cornerRadius: 10)
                    .stroke(isSelected ? Color.accentColor : Color.secondary.opacity(0.4),
                            lineWidth: isSelected ? 2 : 1)
            )
            .opacity(isOnCourt ? 1.0 : 0.55)
            .clipShape(RoundedRectangle(cornerRadius: 10))
        }
        .buttonStyle(.plain)
    }
}

/// One row of the box score. Advanced columns only render for Pro.
struct BoxScoreRow: View {
    let player: Player
    let stats: PlayerStats
    let advanced: Bool

    var body: some View {
        HStack(spacing: 8) {
            Text(player.displayName)
                .frame(maxWidth: .infinity, alignment: .leading)
                .lineLimit(1)
            statCell("\(stats.points)")
            statCell("\(stats.rebounds)")
            statCell("\(stats.assists)")
            statCell("\(stats.fouls)")
            if advanced {
                statCell("\(stats.steals)")
                statCell("\(stats.blocks)")
                statCell("\(stats.turnovers)")
                statCell(Format.signed(stats.plusMinus))
                statCell(Format.minutes(stats.playingSeconds))
            }
        }
        .font(advanced ? .caption : .subheadline)
    }

    private func statCell(_ value: String) -> some View {
        Text(value)
            .frame(width: advanced ? 30 : 40, alignment: .trailing)
            .monospacedDigit()
    }
}

struct BoxScoreHeader: View {
    let advanced: Bool

    var body: some View {
        HStack(spacing: 8) {
            Text("Player")
                .frame(maxWidth: .infinity, alignment: .leading)
            headerCell("PTS")
            headerCell("REB")
            headerCell("AST")
            headerCell("PF")
            if advanced {
                headerCell("STL")
                headerCell("BLK")
                headerCell("TO")
                headerCell("+/-")
                headerCell("MIN")
            }
        }
        .font(.caption.bold())
        .foregroundStyle(.secondary)
    }

    private func headerCell(_ value: String) -> some View {
        Text(value)
            .frame(width: advanced ? 30 : 40, alignment: .trailing)
    }
}
