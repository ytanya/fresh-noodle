import Foundation

private struct NewScheduleRequest: Encodable {
    let customerId: String
    let locationId: String?
    let frequencyDays: Int
    let notes: String?
}

@MainActor
final class ScheduleListViewModel: ObservableObject {
    @Published private(set) var schedules: [Schedule] = []
    @Published private(set) var isLoading = false
    @Published var errorMessage: String?

    func load() async {
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }
        do {
            schedules = try await APIClient.shared.request("/schedules")
        } catch {
            errorMessage = (error as? APIError)?.errorDescription ?? error.localizedDescription
        }
    }

    /// Reloads the full list on success (rather than appending the raw create
    /// response) since `POST /schedules` doesn't include the customer/location
    /// relations that `ScheduleRow` displays.
    func addSchedule(customerId: String, locationId: String?, frequencyDays: Int, notes: String?) async -> Bool {
        do {
            let _: Schedule = try await APIClient.shared.request(
                "/schedules",
                method: "POST",
                body: NewScheduleRequest(
                    customerId: customerId,
                    locationId: locationId,
                    frequencyDays: frequencyDays,
                    notes: notes?.isEmpty == false ? notes : nil
                )
            )
            await load()
            return true
        } catch {
            errorMessage = (error as? APIError)?.errorDescription ?? error.localizedDescription
            return false
        }
    }
}
