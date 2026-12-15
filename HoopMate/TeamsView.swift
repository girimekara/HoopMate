import SwiftUI

struct TeamsView: View {
    @EnvironmentObject private var gameStore: GameStore
    @EnvironmentObject private var store: StoreManager

    @State private var showAddTeam = false
    @State private var newTeamName = ""
    @State private var showPaywall = false

    var body: some View {
        NavigationStack {
            List {
                if gameStore.teams.isEmpty {
                    Section {
                        Text("No teams yet. Add a team and its roster to track player stats during games.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
                ForEach(gameStore.teams) { team in
                    NavigationLink {
                        TeamEditorView(team: team)
                    } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(team.name)
                                .font(.headline)
                            Text(String(localized: "Players") + ": \(team.players.count)")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                .onDelete { offsets in
                    gameStore.deleteTeams(at: offsets)
                }
            }
            .navigationTitle("Teams")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        if let limit = UnlockLimits.savedTeamLimit(isPro: store.isPro),
                           gameStore.teams.count >= limit {
                            showPaywall = true
                        } else {
                            newTeamName = ""
                            showAddTeam = true
                        }
                    } label: {
                        Label("Add Team", systemImage: "plus")
                    }
                }
            }
            .alert("New Team", isPresented: $showAddTeam) {
                TextField("Team name", text: $newTeamName)
                Button("Add") {
                    let name = newTeamName.trimmingCharacters(in: .whitespaces)
                    if !name.isEmpty {
                        gameStore.addTeam(name: name)
                    }
                }
                Button("Cancel", role: .cancel) {}
            }
            .sheet(isPresented: $showPaywall) {
                PaywallView()
                    .environmentObject(store)
            }
        }
    }
}

private struct TeamEditorView: View {
    @EnvironmentObject private var gameStore: GameStore
    @State private var team: Team
    private let originalName: String

    init(team: Team) {
        _team = State(initialValue: team)
        originalName = team.name
    }

    var body: some View {
        Form {
            Section("Team") {
                TextField("Team name", text: $team.name)
            }
            Section {
                ForEach($team.players) { $player in
                    HStack(spacing: 8) {
                        TextField("No.", text: $player.number)
                            .frame(width: 56)
                            .keyboardType(.numberPad)
                        TextField("Player name", text: $player.name)
                    }
                }
                .onDelete { offsets in
                    team.players.remove(atOffsets: offsets)
                }
                Button {
                    team.players.append(Player(name: "", number: ""))
                } label: {
                    Label("Add Player", systemImage: "plus")
                }
            } header: {
                Text("Roster")
            } footer: {
                Text("The first five players start on court. You can change who is on court during the game with Sub In / Sub Out.")
            }
        }
        .navigationTitle(team.name.isEmpty ? String(localized: "Team") : team.name)
        .onDisappear {
            var saved = team
            let trimmedName = team.name.trimmingCharacters(in: .whitespaces)
            saved.name = trimmedName.isEmpty ? originalName : trimmedName
            saved.players = team.players.filter {
                !$0.name.trimmingCharacters(in: .whitespaces).isEmpty
            }
            gameStore.updateTeam(saved)
        }
    }
}
