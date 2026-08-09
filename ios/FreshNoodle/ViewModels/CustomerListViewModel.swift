import Foundation

private struct NewCustomerRequest: Encodable {
    let name: String
    let phone: String?
    let notes: String?
}

@MainActor
final class CustomerListViewModel: ObservableObject {
    @Published private(set) var customers: [Customer] = []
    @Published private(set) var isLoading = false
    @Published var errorMessage: String?
    @Published var searchText: String = ""

    var filteredCustomers: [Customer] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return customers }
        return customers.filter { $0.name.localizedCaseInsensitiveContains(query) }
    }

    func load() async {
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }
        do {
            customers = try await APIClient.shared.request("/customers")
        } catch {
            errorMessage = (error as? APIError)?.errorDescription ?? error.localizedDescription
        }
    }

    func createCustomer(name: String, phone: String?, notes: String?) async -> Customer? {
        do {
            let customer: Customer = try await APIClient.shared.request(
                "/customers",
                method: "POST",
                body: NewCustomerRequest(
                    name: name,
                    phone: phone?.isEmpty == false ? phone : nil,
                    notes: notes?.isEmpty == false ? notes : nil
                )
            )
            customers.append(customer)
            customers.sort { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
            return customer
        } catch {
            errorMessage = (error as? APIError)?.errorDescription ?? error.localizedDescription
            return nil
        }
    }
}
