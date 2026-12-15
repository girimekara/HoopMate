import Foundation
import StoreKit

/// Free / Pro limits defined by the product spec (2026-12-15).
/// Recording a game is always free — nobody should hit a paywall
/// courtside mid-game. Pro adds storage and deeper statistics.
enum UnlockLimits {
    /// Free: save up to 2 teams. Pro: unlimited (nil).
    static func savedTeamLimit(isPro: Bool) -> Int? { isPro ? nil : 2 }
    /// Free: keep the most recent 5 finished games. Pro: unlimited (nil).
    static func historyLimit(isPro: Bool) -> Int? { isPro ? nil : 5 }
    /// Free: basic box score (points, rebounds, assists, fouls).
    /// Pro: shooting splits, steals/blocks/turnovers, +/-, minutes.
    static func canViewAdvancedStats(isPro: Bool) -> Bool { isPro }
    /// Free: plain-text box score via share sheet. Pro: CSV file export.
    static func canExportCSV(isPro: Bool) -> Bool { isPro }
}

/// StoreKit 2 manager for the one-time (non-consumable) Pro unlock, $4.99.
/// No subscription. The product must be registered in App Store Connect
/// (and in HoopMate.storekit for local testing) before purchase works.
/// Mirrors the SignalMate StoreManager pattern.
@MainActor
final class StoreManager: ObservableObject {
    static let proProductID = "com.hoopmate.pro.unlock"

    @Published private(set) var isPro = false
    @Published private(set) var product: Product?
    @Published var purchaseMessage: String?

    private var updatesTask: Task<Void, Never>? = nil

    init() {
        updatesTask = listenForTransactions()
        Task { await loadProduct() }
    }

    deinit {
        updatesTask?.cancel()
    }

    func loadProduct() async {
        do {
            let products = try await Product.products(for: [Self.proProductID])
            product = products.first
        } catch {
            purchaseMessage = error.localizedDescription
        }
        await refreshEntitlements()
    }

    func refreshEntitlements() async {
        var owned = false
        for await result in StoreKit.Transaction.currentEntitlements {
            if case .verified(let transaction) = result, transaction.productID == Self.proProductID {
                owned = true
            }
        }
        isPro = owned
    }

    func purchase() async {
        guard let product else {
            purchaseMessage = String(localized: "The Pro product is not available yet.")
            return
        }
        do {
            let result = try await product.purchase()
            switch result {
            case .success(let verification):
                if case .verified(let transaction) = verification {
                    await transaction.finish()
                    isPro = true
                }
            case .userCancelled, .pending:
                break
            @unknown default:
                break
            }
        } catch {
            purchaseMessage = error.localizedDescription
        }
    }

    func restorePurchases() async {
        do {
            try await AppStore.sync()
        } catch {
            purchaseMessage = error.localizedDescription
        }
        await refreshEntitlements()
    }

    private func listenForTransactions() -> Task<Void, Never> {
        Task(priority: .background) {
            for await result in StoreKit.Transaction.updates {
                if case .verified(let transaction) = result {
                    await transaction.finish()
                    await self.refreshEntitlements()
                }
            }
        }
    }
}
