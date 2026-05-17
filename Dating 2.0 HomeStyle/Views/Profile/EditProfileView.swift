import SwiftUI

struct EditProfileView: View {
    @StateObject private var viewModel = ProfileSetupViewModel()

    let profile: UserProfile
    let onSave: (UserProfile) -> Void

    var body: some View {
        Form {
            Section {
                Text("Pflichtangaben wie Name, Kontakt, Geburtsdaten, Adresse, Koerperdaten und Bilder bleiben nach der Registrierung gesperrt.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            Section("Bearbeitbare Profilangaben") {
                Picker("Gesuchtes Geschlecht", selection: $viewModel.seekingGender) {
                    ForEach(Gender.allCases) { gender in
                        Text(gender.title).tag(gender)
                    }
                }

                Picker("Bevorzugter Kontakt", selection: $viewModel.preferredContact) {
                    ForEach(UserProfile.ContactMethod.allCases) { method in
                        Text(method.title).tag(method)
                    }
                }

                TextField("Beruf", text: $viewModel.occupation)

                Picker("Bindungsstil", selection: $viewModel.attachmentStyle) {
                    ForEach(AttachmentStyle.allCases) { style in
                        Text(style.title).tag(style)
                    }
                }
            }

            Section("Hobbies (mind. 5, max. 10)") {
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                    ForEach(HobbyOption.allCases) { hobby in
                        SelectableChip(
                            title: hobby.title,
                            isSelected: viewModel.selectedHobbies.contains(hobby),
                            activeColor: .teal
                        ) {
                            viewModel.toggleHobby(hobby)
                        }
                    }
                }

                Text("Ausgewaehlt: \(viewModel.selectedHobbies.count)/10")
                    .font(.footnote)
                    .foregroundStyle((5...10).contains(viewModel.selectedHobbies.count) ? .green : .secondary)
            }

            Section("Charaktereigenschaften (max. 5)") {
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                    ForEach(PersonalityTrait.allCases) { trait in
                        SelectableChip(
                            title: trait.title,
                            isSelected: viewModel.selectedPersonalityTraits.contains(trait),
                            activeColor: .orange
                        ) {
                            viewModel.togglePersonalityTrait(trait)
                        }
                    }
                }

                Text("Ausgewaehlt: \(viewModel.selectedPersonalityTraits.count)/5")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            Section("Beschreibung") {
                TextField("Beschreibe dich (max. 1000 Zeichen)", text: $viewModel.bio, axis: .vertical)
                    .lineLimit(5...12)

                HStack {
                    Spacer()
                    Text("\(viewModel.bio.count)/1000")
                        .font(.footnote)
                        .foregroundStyle(viewModel.bio.count <= 1000 ? AnyShapeStyle(.secondary) : AnyShapeStyle(.red))
                }
            }

            Section {
                Button("Aenderungen speichern") {
                    onSave(viewModel.buildProfile())
                }
                .buttonStyle(.borderedProminent)
                .frame(maxWidth: .infinity)
                .disabled(!viewModel.canSave)
            }
        }
        .navigationTitle("Profil bearbeiten")
        .onAppear {
            viewModel.applyExistingProfile(profile)
        }
        .onChange(of: viewModel.bio) { _, _ in
            viewModel.enforceBioLimit()
        }
    }
}

private struct SelectableChip: View {
    let title: String
    let isSelected: Bool
    let activeColor: Color
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            Text(title)
                .font(.subheadline.weight(.medium))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
                .background(backgroundColor, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .stroke(borderColor, lineWidth: 1.2)
                )
        }
        .buttonStyle(.plain)
    }

    private var backgroundColor: Color {
        isSelected ? activeColor.opacity(0.18) : Color(.secondarySystemBackground)
    }

    private var borderColor: Color {
        isSelected ? activeColor : .clear
    }
}

#Preview {
    NavigationStack {
        EditProfileView(profile: MockProfiles.currentUser) { _ in }
    }
}