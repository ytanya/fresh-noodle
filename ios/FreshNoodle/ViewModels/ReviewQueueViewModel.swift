import Foundation

/// Loads the owner's review queue: deliveries the matcher couldn't confidently
/// file under an existing customer/location.
@MainActor
final class ReviewQueueViewModel: ObservableObject {
    @Published private(set) var deliveries: [Delivery] = []
    @Published private(set) var isLoading = false
    @Published var errorMessage: String?

    func load() async {
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }

        do {
            deliveries = try await APIClient.shared.request("/deliveries", query: ["status": DeliveryStatus.pendingReview.rawValue])
        } catch {
            errorMessage = (error as? APIError)?.errorDescription ?? error.localizedDescription
        }
    }

    /// Removes a delivery from the queue once it's been resolved, without a full reload.
    func removeResolved(_ deliveryId: String) {
        deliveries.removeAll { $0.id == deliveryId }
    }
}
