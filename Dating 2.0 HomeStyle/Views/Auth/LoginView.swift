import SwiftUI

struct LoginView: View {
    @Environment(\.dismiss) private var dismiss

    @State private var email = ""
    @State private var password = ""
    @State private var errorText = ""

    let hasRegisteredAccount: Bool
    let onLogin: (String, String) -> String?
    let onRegister: (String, String) -> String?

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
                    let result = onLogin(email, password)
                    if let result {
                        errorText = result
                    } else {
                        errorText = ""
                        dismiss()
                    }
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .frame(maxWidth: .infinity)
                .disabled(isInputInvalid)

                Button("Registrieren") {
                    let result = onRegister(email, password)
                    if let result {
                        errorText = result
                    } else {
                        errorText = ""
                        dismiss()
                    }
                }
                .buttonStyle(.bordered)
                .controlSize(.large)
                .frame(maxWidth: .infinity)
                .disabled(isInputInvalid)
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
