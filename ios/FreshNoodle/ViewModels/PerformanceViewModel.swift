import Foundation

/// Backs both the shipper's own performance summary (`/performance/me`) and
/// the owner's all-shippers view (`/performance/shippers`).
@MainActor
final class PerformanceViewModel: ObservableObject {
    @Published private(set) var mySummary: ShipperPerformance?
    @Published private(set) var allShippers: [ShipperPerformance] = []
    @Published private(set) var isLoading = false
    @Published var errorMessage: String?

    private let scope: Scope

    enum Scope {
        case me
        case allShippers
    }

    init(scope: Scope) {
        self.scope = scope
    }

    func load() async {
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }

        do {
            switch scope {
            case .me:
                mySummary = try await APIClient.shared.request("/performance/me")
            case .allShippers:
                allShippers = try await APIClient.shared.request("/performance/shippers")
            }
        } catch {
            errorMessage = (error as? APIError)?.errorDescription ?? error.localizedDescription
        }
    }
}
