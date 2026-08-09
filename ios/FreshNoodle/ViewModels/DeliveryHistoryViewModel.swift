import Foundation

/// Backs both the shipper's own delivery history and the owner's all-deliveries
/// / review-queue views. The server already scopes results to "my deliveries"
/// for a SHIPPER token, so `statusFilter` is the only query param this needs.
@MainActor
final class DeliveryHistoryViewModel: ObservableObject {
    @Published private(set) var deliveries: [Delivery] = []
    @Published private(set) var isLoading = false
    @Published var errorMessage: String?
    @Published var searchText: String = ""

    private let statusFilter: DeliveryStatus?

    init(statusFilter: DeliveryStatus? = nil) {
        self.statusFilter = statusFilter
    }

    var filteredDeliveries: [Delivery] {
        Self.filter(deliveries, matching: searchText)
    }

    /// Pure client-side search over customer/store/shipper name and the
    /// shipper's optional name hint. Factored out (rather than inlined in the
    /// computed property) so it's directly unit-testable without needing a
    /// live `deliveries` array populated from the network.
    static func filter(_ deliveries: [Delivery], matching searchText: String) -> [Delivery] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !query.isEmpty else { return deliveries }
        return deliveries.filter { delivery in
            let haystack = [
                delivery.customer?.name,
                delivery.location?.name,
                delivery.location?.address,
                delivery.shipper?.name,
                delivery.nameHint,
            ]
            .compactMap { $0 }
            .joined(separator: " ")
            .lowercased()
            return haystack.contains(query)
        }
    }

    func load() async {
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }

        var query: [String: String] = [:]
        if let statusFilter {
            query["status"] = statusFilter.rawValue
        }

        do {
            deliveries = try await APIClient.shared.request("/deliveries", query: query)
        } catch {
            errorMessage = (error as? APIError)?.errorDescription ?? error.localizedDescription
        }
    }
}
