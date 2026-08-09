import Foundation

private struct NewLocationRequest: Encodable {
    let name: String?
    let address: String?
    let latitude: Double
    let longitude: Double
}

@MainActor
final class CustomerDetailViewModel: ObservableObject {
    @Published private(set) var customer: Customer?
    @Published private(set) var payments: [PaymentWithDelivery] = []
    @Published private(set) var totalCollected: Double = 0
    @Published private(set) var isLoading = false
    @Published var errorMessage: String?

    private let customerId: String

    init(customerId: String) {
        self.customerId = customerId
    }

    func load() async {
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }
        do {
            async let customerFetch: Customer = APIClient.shared.request("/customers/\(customerId)")
            async let paymentsFetch: CustomerPaymentsResponse = APIClient.shared.request("/customers/\(customerId)/payments")
            let (customer, paymentsResponse) = try await (customerFetch, paymentsFetch)
            self.customer = customer
            self.payments = paymentsResponse.payments
            self.totalCollected = paymentsResponse.total
        } catch {
            errorMessage = (error as? APIError)?.errorDescription ?? error.localizedDescription
        }
    }

    func addLocation(name: String?, address: String?, latitude: Double, longitude: Double) async -> Bool {
        do {
            let location: StoreLocation = try await APIClient.shared.request(
                "/customers/\(customerId)/locations",
                method: "POST",
                body: NewLocationRequest(
                    name: name?.isEmpty == false ? name : nil,
                    address: address?.isEmpty == false ? address : nil,
                    latitude: latitude,
                    longitude: longitude
                )
            )
            customer?.locations?.append(location)
            return true
        } catch {
            errorMessage = (error as? APIError)?.errorDescription ?? error.localizedDescription
            return false
        }
    }
}
