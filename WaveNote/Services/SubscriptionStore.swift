import StoreKit

@Observable
final class SubscriptionStore {
    static let shared = SubscriptionStore()
    static let annualProductID = "ai.wavenote.app.annual"
    private static let supportedProductIDs: Set<String> = [annualProductID]

    private(set) var product: Product?
    private(set) var hasSubscription = false
    private(set) var isLoading = false
    private(set) var isProcessing = false
    private(set) var isPending = false
    private(set) var message: String?
    private var productLoadID = UUID()

    @ObservationIgnored private var transactionUpdates: Task<Void, Never>?

    private init() {}

    func start() async {
        if transactionUpdates == nil {
            transactionUpdates = Task { [weak self] in
                for await update in Transaction.updates {
                    guard let self else { return }
                    guard case .verified(let transaction) = update,
                          Self.supportedProductIDs.contains(transaction.productID) else { continue }
                    await refreshEntitlements()
                    isPending = false
                    await transaction.finish()
                }
            }
        }
        await refreshEntitlements()
    }

    func loadProduct() async {
        let loadID = UUID()
        productLoadID = loadID
        product = nil
        isLoading = true
        message = nil
        defer {
            if productLoadID == loadID { isLoading = false }
        }

        do {
            let products = try await Product.products(for: [Self.annualProductID])
            guard productLoadID == loadID else { return }
            product = products.first {
                $0.id == Self.annualProductID && $0.type == .autoRenewable &&
                    $0.subscription?.subscriptionPeriod.unit == .year &&
                    $0.subscription?.subscriptionPeriod.value == 1
            }
            if product == nil {
                message = "The annual subscription is currently unavailable in this App Store region."
            }
        } catch is CancellationError {
            return
        } catch {
            guard productLoadID == loadID else { return }
            message = "Could not load the App Store price. \(error.localizedDescription)"
        }
    }

    func purchase(_ product: Product) async {
        guard !isProcessing, !isPending, !hasSubscription, self.product?.id == product.id else { return }
        isProcessing = true
        message = nil
        defer { isProcessing = false }

        do {
            switch try await product.purchase() {
            case .success(.verified(let transaction)):
                guard Self.supportedProductIDs.contains(transaction.productID) else { return }
                await refreshEntitlements()
                await transaction.finish()
            case .success(.unverified):
                message = "Apple could not verify this purchase."
            case .pending:
                isPending = true
            case .userCancelled:
                break
            @unknown default:
                message = "The App Store returned an unexpected purchase result."
            }
        } catch {
            message = "Purchase failed. \(error.localizedDescription)"
        }
    }

    func restore() async {
        guard !isProcessing else { return }
        isProcessing = true
        message = nil
        defer { isProcessing = false }

        do {
            try await AppStore.sync()
            await refreshEntitlements()
            if !hasSubscription { message = "No active VoicePad subscription was found." }
        } catch {
            message = "Could not restore purchases. \(error.localizedDescription)"
        }
    }

    func refreshEntitlements() async {
        #if DEBUG && targetEnvironment(simulator)
        if let localStatus = Self.localPreviewStatus {
            hasSubscription = localStatus
            isPending = false
            return
        }
        #endif

        var active = false
        for await entitlement in Transaction.currentEntitlements {
            guard case .verified(let transaction) = entitlement,
                  Self.supportedProductIDs.contains(transaction.productID),
                  transaction.revocationDate == nil, !transaction.isUpgraded else { continue }
            active = true
            break
        }
        hasSubscription = active
        if active { isPending = false }
    }

    #if DEBUG && targetEnvironment(simulator)
    private static var localPreviewStatus: Bool? {
        let arguments = ProcessInfo.processInfo.arguments
        if arguments.contains("-VoicePadPreviewSubscribed") { return true }
        if arguments.contains("-VoicePadPreviewUnsubscribed") { return false }
        return nil
    }
    #endif
}
