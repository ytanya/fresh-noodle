import SwiftUI

/// Top-level router: unauthenticated shows the auth flow, otherwise routes to
/// the shipper or owner tab shell based on the logged-in user's role.
struct RootView: View {
    @EnvironmentObject private var session: SessionStore

    var body: some View {
        Group {
            if let user = session.currentUser {
                switch user.role {
                case .shipper:
                    ShipperRootView()
                case .owner:
                    OwnerRootView()
                }
            } else {
                AuthView()
            }
        }
    }
}
