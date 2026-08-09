import Foundation

private struct ResolveExistingRequest: Encodable {
    let customerId: String
    let locationId: String
}

private struct NewCustomerPayload: Encodable {
    let name: String
    let phone: String?
    let locationName: String?
}

private struct ResolveNewCustomerRequest: Encodable {
    let newCustomer: NewCustomerPayload
}

private struct NewLocationRequest: Encodable {
    let name: String?
    let address: String?
    let latitude: Double
    let longitude: Double
}

/// Resolves a single review-queue delivery. Supports the two owner actions
/// from the product spec: link to an already-known customer/location, or
/// create a brand new customer. "Link the new location to an existing
/// customer" is composed client-side from two already-tested backend
/// primitives — `POST /customers/:id/locations` to create the location at
/// the delivery's captured coordinates, then the existing-location resolve
/// call — rather than adding a third backend resolve variant for one MVP path.
@MainActor
final class ReviewResolveViewModel: ObservableObject {
    @Published private(set) var customers: [Customer] = []
    @Published private(set) var isLoadingCustomers = false
    @Published private(set) var isResolving = false
    @Published var errorMessage: String?

    func loadCustomers() async {
        isLoadingCustomers = true
        defer { isLoadingCustomers = false }
        do {
            customers = try await APIClient.shared.request("/customers")
        } catch {
            errorMessage = (error as? APIError)?.errorDescription ?? error.localizedDescription
        }
    }

    /// Owner recognized this delivery as one of the ranked candidates (or any
    /// other already-known location) surfaced at capture time.
    func resolveWithExistingLocation(deliveryId: String, customerId: String, locationId: String) async -> Delivery? {
        isResolving = true
        errorMessage = nil
        defer { isResolving = false }
        do {
            return try await APIClient.shared.request(
                "/deliveries/\(deliveryId)/resolve",
                method: "POST",
                body: ResolveExistingRequest(customerId: customerId, locationId: locationId)
            )
        } catch {
            errorMessage = (error as? APIError)?.errorDescription ?? error.localizedDescription
            return nil
        }
    }

    /// Owner picked an existing customer whose store at this GPS point isn't
    /// registered yet: create the location there, then link the delivery to it.
    func resolveWithNewLocation(
        delivery: Delivery,
        customerId: String,
        locationName: String?,
        address: String?
    ) async -> Delivery? {
        isResolving = true
        errorMessage = nil
        defer { isResolving = false }
        do {
            let location: StoreLocation = try await APIClient.shared.request(
                "/customers/\(customerId)/locations",
                method: "POST",
                body: NewLocationRequest(
                    name: locationName?.isEmpty == false ? locationName : nil,
                    address: address?.isEmpty == false ? address : nil,
                    latitude: delivery.capturedLatitude,
                    longitude: delivery.capturedLongitude
                )
            )
            return try await APIClient.shared.request(
                "/deliveries/\(delivery.id)/resolve",
                method: "POST",
                body: ResolveExistingRequest(customerId: customerId, locationId: location.id)
            )
        } catch {
            errorMessage = (error as? APIError)?.errorDescription ?? error.localizedDescription
            return nil
        }
    }

    func resolveWithNewCustomer(
        deliveryId: String,
        name: String,
        phone: String?,
        locationName: String?
    ) async -> Delivery? {
        isResolving = true
        errorMessage = nil
        defer { isResolving = false }
        do {
            return try await APIClient.shared.request(
                "/deliveries/\(deliveryId)/resolve",
                method: "POST",
                body: ResolveNewCustomerRequest(
                    newCustomer: NewCustomerPayload(
                        name: name,
                        phone: phone?.isEmpty == false ? phone : nil,
                        locationName: locationName?.isEmpty == false ? locationName : nil
                    )
                )
            )
        } catch {
            errorMessage = (error as? APIError)?.errorDescription ?? error.localizedDescription
            return nil
        }
    }
}
