import Foundation
import StoreKit

enum TokenPackPurchaseResult {
    case purchased(tokens: Int)
    case pending
    case cancelled
    case failed(String)
}

@MainActor
final class AppleIAPTokenStore {
    static let tokenPackProductID = "com.tobede.dating20.tokens10"

    private enum StorageKeys {
        static let grantedTransactionIDs = "storekit.grantedTokenTransactionIDs"
    }

    private let defaults: UserDefaults
    private let grantedTokens: @MainActor (Int) -> Void
    private let tokenPackSize: Int
    private var transactionListenerTask: Task<Void, Never>?
    private var tokenPackProduct: Product?

    init(defaults: UserDefaults = .standard, tokenPackSize: Int = 10, grantedTokens: @escaping @MainActor (Int) -> Void) {
        self.defaults = defaults
        self.grantedTokens = grantedTokens
        self.tokenPackSize = tokenPackSize
    }

    deinit {
        transactionListenerTask?.cancel()
    }

    func start() {
        guard transactionListenerTask == nil else {
            return
        }

        transactionListenerTask = Task {
            for await update in Transaction.updates {
                _ = await self.handle(transactionResult: update)
            }
        }

        Task {
            try? await loadProductsIfNeeded()
            await consumeUnfinishedTransactions()
        }
    }

    func purchaseTokenPack() async -> TokenPackPurchaseResult {
        do {
            try await loadProductsIfNeeded()
        } catch {
            return .failed(error.localizedDescription)
        }

        guard let tokenPackProduct else {
            return .failed("Das Token-Paket ist in App Store Connect noch nicht verfuegbar. Pruefe die Produkt-ID \(Self.tokenPackProductID).")
        }

        do {
            let purchaseResult = try await tokenPackProduct.purchase()
            switch purchaseResult {
            case .success(let verificationResult):
                return await handle(transactionResult: verificationResult, shouldReturnPurchaseResult: true)
            case .pending:
                return .pending
            case .userCancelled:
                return .cancelled
            @unknown default:
                return .failed("Der Kaufstatus konnte nicht eindeutig verarbeitet werden.")
            }
        } catch {
            return .failed(error.localizedDescription)
        }
    }

    private func loadProductsIfNeeded() async throws {
        if tokenPackProduct != nil {
            return
        }

        let products = try await Product.products(for: [Self.tokenPackProductID])
        tokenPackProduct = products.first(where: { $0.id == Self.tokenPackProductID })
    }

    private func consumeUnfinishedTransactions() async {
        for await entitlement in Transaction.unfinished {
            _ = await handle(transactionResult: entitlement)
        }
    }

    private func handle(transactionResult: VerificationResult<Transaction>, shouldReturnPurchaseResult: Bool = false) async -> TokenPackPurchaseResult {
        switch transactionResult {
        case .unverified:
            return .failed("Der In-App-Kauf konnte auf diesem Geraet nicht verifiziert werden.")
        case .verified(let transaction):
            let granted = apply(transaction: transaction)
            await transaction.finish()
            if shouldReturnPurchaseResult {
                return .purchased(tokens: granted ? tokenPackSize : 0)
            }
            return .purchased(tokens: granted ? tokenPackSize : 0)
        }
    }

    private func apply(transaction: Transaction) -> Bool {
        let transactionID = String(transaction.id)
        var grantedTransactionIDs = Set(defaults.stringArray(forKey: StorageKeys.grantedTransactionIDs) ?? [])

        guard !grantedTransactionIDs.contains(transactionID) else {
            return false
        }

        grantedTransactionIDs.insert(transactionID)
        defaults.set(Array(grantedTransactionIDs), forKey: StorageKeys.grantedTransactionIDs)
        grantedTokens(tokenPackSize)
        return true
    }
}