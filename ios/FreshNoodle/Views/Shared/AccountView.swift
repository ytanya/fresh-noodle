import SwiftUI

struct AccountView: View {
    @EnvironmentObject private var session: SessionStore

    var body: some View {
        NavigationStack {
            List {
                if let user = session.currentUser {
                    Section {
                        LabeledContent("Name", value: user.name)
                        LabeledContent("Email", value: user.email)
                        LabeledContent("Role", value: user.role == .shipper ? "Shipper" : "Business owner")
                    }
                }
                Section {
                    Button("Log Out", role: .destructive) {
                        session.logout()
                    }
                }
            }
            .navigationTitle("Account")
        }
    }
}
