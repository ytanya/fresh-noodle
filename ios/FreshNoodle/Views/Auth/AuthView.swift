import SwiftUI

struct AuthView: View {
    @EnvironmentObject private var session: SessionStore
    @State private var mode: Mode = .login

    private enum Mode: String, CaseIterable, Hashable {
        case login = "Log In"
        case register = "Sign Up"
    }

    @State private var email = ""
    @State private var password = ""
    @State private var name = ""
    @State private var role: Role = .shipper

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Mode", selection: $mode) {
                        ForEach(Mode.allCases, id: \.self) { mode in
                            Text(mode.rawValue).tag(mode)
                        }
                    }
                    .pickerStyle(.segmented)
                    .listRowBackground(Color.clear)
                }

                if mode == .register {
                    Section("Your details") {
                        TextField("Full name", text: $name)
                        Picker("Role", selection: $role) {
                            Text("Shipper").tag(Role.shipper)
                            Text("Business owner").tag(Role.owner)
                        }
                    }
                }

                Section("Account") {
                    TextField("Email", text: $email)
                        .textContentType(.emailAddress)
                        .keyboardType(.emailAddress)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    SecureField("Password", text: $password)
                        .textContentType(mode == .login ? .password : .newPassword)
                }

                if let errorMessage = session.errorMessage {
                    ErrorBanner(message: errorMessage)
                }

                Section {
                    Button {
                        Task { await submit() }
                    } label: {
                        if session.isLoading {
                            ProgressView().frame(maxWidth: .infinity)
                        } else {
                            Text(mode.rawValue).frame(maxWidth: .infinity)
                        }
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(!canSubmit || session.isLoading)
                }
            }
            .navigationTitle("Fresh Noodle")
        }
    }

    private var canSubmit: Bool {
        guard !email.isEmpty, !password.isEmpty else { return false }
        if mode == .register { return !name.isEmpty }
        return true
    }

    private func submit() async {
        switch mode {
        case .login:
            await session.login(email: email, password: password)
        case .register:
            await session.register(name: name, email: email, password: password, role: role)
        }
    }
}
