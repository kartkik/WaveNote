import Foundation
import Security

@Observable
final class TranscriptionAccess {
    static let shared = TranscriptionAccess()
    nonisolated static let trialDuration: TimeInterval = 60

    enum Permit {
        case subscription
        case trial(UUID)

        var isTrial: Bool {
            if case .trial = self { return true }
            return false
        }
    }

    private let persistUsage: () throws -> Void
    private(set) var trialUsed = false
    private var reservation: UUID?

    convenience init() {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: "ai.wavenote.app",
            kSecAttrAccount as String: "voicepad-transcription-trial"
        ]
        // Any unexpected read failure disables eligibility rather than reopening a used trial.
        let used = SecItemCopyMatching(query as CFDictionary, nil) != errSecItemNotFound
        self.init(trialUsed: used) {
            var item = query
            item[kSecValueData as String] = Data([1])
            item[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
            switch SecItemAdd(item as CFDictionary, nil) {
            case errSecSuccess: break
            case errSecDuplicateItem: throw AccessError.subscriptionRequired
            default: throw AccessError.trialUnavailable
            }
        }
    }

    init(trialUsed: Bool, persistUsage: @escaping () throws -> Void) {
        self.trialUsed = trialUsed
        self.persistUsage = persistUsage
    }

    var canStart: Bool { SubscriptionStore.shared.hasSubscription || (!trialUsed && reservation == nil) }

    func reserve(hasSubscription: Bool) throws -> Permit {
        if hasSubscription { return .subscription }
        guard !trialUsed, reservation == nil else { throw AccessError.subscriptionRequired }
        let id = UUID()
        reservation = id
        return .trial(id)
    }

    func consume(_ permit: Permit) throws {
        guard case .trial(let id) = permit else { return }
        guard !trialUsed, reservation == id else { throw AccessError.subscriptionRequired }

        do {
            try persistUsage()
        } catch AccessError.subscriptionRequired {
            trialUsed = true
            reservation = nil
            throw AccessError.subscriptionRequired
        }
        trialUsed = true
        reservation = nil
    }

    func release(_ permit: Permit) {
        if case .trial(let id) = permit, reservation == id { reservation = nil }
    }

    enum AccessError: LocalizedError {
        case subscriptionRequired, trialUnavailable

        var errorDescription: String? {
            switch self {
            case .subscriptionRequired: "The one-time transcription preview is used. Subscribe to transcribe more."
            case .trialUnavailable: "Could not start the free transcription preview on this device."
            }
        }
    }
}
