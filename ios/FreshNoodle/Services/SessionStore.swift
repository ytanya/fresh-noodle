import Foundation

private struct LoginRequest: Encodable {
    let email: String
    let password: String
}

private struct RegisterRequest: Encodable {
    let email: String
    let password: String
    let name: String
    let role: Role
}

/// App-wide auth/session state. Persists the JWT in the Keychain and a
/// lightweight cached `User` (name/email/role — nothing sensitive) in
/// UserDefaults so the app can restore a session on relaunch without a
/// dedicated `/auth/me` endpoint.
@MainActor
final class SessionStore: ObservableObject {
    static let shared = SessionStore()

    @Published private(set) var currentUser: User?
    @Published var isLoading = false
    @Published var errorMessage: String?

    private let tokenKey = "authToken"
    private let cachedUserKey = "cachedUser"

    private init() {
        restoreSession()
    }

    private func restoreSession() {
        guard let token = KeychainStore.read(forKey: tokenKey) else { return }
        guard
            let data = UserDefaults.standard.data(forKey: cachedUserKey),
            let user = try? JSONDecoder().decode(User.self, from: data)
        else { return }

        currentUser = user
        let client = APIClient.shared
        Task { await client.setToken(token) }
    }

    func login(email: String, password: String) async {
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }

        do {
            let response: AuthResponse = try await APIClient.shared.request(
                "/auth/login",
                method: "POST",
                body: LoginRequest(email: email, password: password)
            )
            await applySuccessfulAuth(response)
        } catch {
            errorMessage = friendlyMessage(for: error)
        }
    }

    func register(name: String, email: String, password: String, role: Role) async {
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }

        do {
            let response: AuthResponse = try await APIClient.shared.request(
                "/auth/register",
                method: "POST",
                body: RegisterRequest(email: email, password: password, name: name, role: role)
            )
            await applySuccessfulAuth(response)
        } catch {
            errorMessage = friendlyMessage(for: error)
        }
    }

    func logout() {
        currentUser = nil
        KeychainStore.delete(forKey: tokenKey)
        UserDefaults.standard.removeObject(forKey: cachedUserKey)
        let client = APIClient.shared
        Task { await client.setToken(nil) }
    }

    private func applySuccessfulAuth(_ response: AuthResponse) async {
        currentUser = response.user
        KeychainStore.save(response.token, forKey: tokenKey)
        if let data = try? JSONEncoder().encode(response.user) {
            UserDefaults.standard.set(data, forKey: cachedUserKey)
        }
        await APIClient.shared.setToken(response.token)
    }

    private func friendlyMessage(for error: Error) -> String {
        (error as? APIError)?.errorDescription ?? error.localizedDescription
    }
}
