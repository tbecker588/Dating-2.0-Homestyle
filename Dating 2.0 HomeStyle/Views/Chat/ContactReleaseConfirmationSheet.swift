import SwiftUI

struct ContactReleaseConfirmationSheet: View {
    let sharedContactInfo: SharedContactInfo
    let onConfirm: () -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var hasConfirmedPrivacyRelease = false

    var body: some View {
        NavigationStack {
            Form {
                Section("Diese Kontaktdaten werden freigegeben") {
                    if let email = sharedContactInfo.email {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("E-Mail")
                                .foregroundStyle(.primary)
                            Text(email)
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                    }

                    if let phoneNumber = sharedContactInfo.phoneNumber {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Telefon")
                                .foregroundStyle(.primary)
                            Text(phoneNumber)
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                    }
                }

                Section {
                    Toggle("Ich bestaetige, dass ich diese Kontaktdaten bewusst freigebe und den Datenschutz fuer diesen Kontakt aufhebe.", isOn: $hasConfirmedPrivacyRelease)
                }

                Section {
                    Button("Kontaktdaten jetzt freigeben") {
                        onConfirm()
                        dismiss()
                    }
                    .disabled(!hasConfirmedPrivacyRelease)
                }
            }
            .navigationTitle("Kontaktdaten freigeben")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Schliessen") {
                        dismiss()
                    }
                }
            }
        }
    }
}