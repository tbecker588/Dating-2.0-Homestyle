import SwiftUI

struct LoginView: View {
    @Environment(\.dismiss) private var dismiss

    @State private var email = ""
    @State private var password = ""
    @State private var errorText = ""
    @State private var isSubmitting = false

    let hasRegisteredAccount: Bool
    let onLogin: (String, String) async -> String?
    let onRegister: (String, String) async -> String?

    var body: some View {
        VStack(spacing: 24) {
            Spacer()

            VStack(spacing: 12) {
                Text("Anmeldung")
                    .font(.largeTitle.weight(.bold))
                Text("Mit Zugangsdaten anmelden oder neu registrieren")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }

            VStack(spacing: 14) {
                TextField("E-Mail", text: $email)
                    .textInputAutocapitalization(.never)
                    .keyboardType(.emailAddress)
                    .padding(14)
                    .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 14))

                SecureField("Passwort", text: $password)
                    .textInputAutocapitalization(.never)
                    .padding(14)
                    .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 14))

                if !errorText.isEmpty {
                    Text(errorText)
                        .font(.footnote)
                        .foregroundStyle(.red)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }

                Button("Anmelden") {
                    Task {
                        isSubmitting = true
                        defer { isSubmitting = false }

                        let result = await onLogin(email, password)
                        if let result {
                            errorText = result
                        } else {
                            errorText = ""
                            dismiss()
                        }
                    }
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .frame(maxWidth: .infinity)
                .disabled(isInputInvalid || isSubmitting)

                Button("Registrieren") {
                    Task {
                        isSubmitting = true
                        defer { isSubmitting = false }

                        let result = await onRegister(email, password)
                        if let result {
                            errorText = result
                        } else {
                            errorText = ""
                            dismiss()
                        }
                    }
                }
                .buttonStyle(.bordered)
                .controlSize(.large)
                .frame(maxWidth: .infinity)
                .disabled(isInputInvalid || isSubmitting)

                Text("Neue Konten bekommen sofort eine Bestaetigungs-Mail. Anmeldung und Profil-Setup laufen trotzdem direkt weiter.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)

                if isSubmitting {
                    ProgressView()
                        .frame(maxWidth: .infinity)
                }
            }

            Spacer()
            Text(hasRegisteredAccount ? "Bestehendes Konto erkannt." : "Noch kein Konto vorhanden. Bitte registrieren.")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .padding(24)
        .background(
            LinearGradient(
                colors: [Color(.systemBackground), Color(.systemTeal).opacity(0.12)],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()
        )
    }

    private var isInputInvalid: Bool {
        email.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            || password.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
}

#Preview {
    LoginView(hasRegisteredAccount: false, onLogin: { _, _ in nil }, onRegister: { _, _ in nil })
}
