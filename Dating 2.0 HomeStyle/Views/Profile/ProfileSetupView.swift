import SwiftUI
import PhotosUI

struct ProfileSetupView: View {
    @StateObject private var viewModel = ProfileSetupViewModel()
    @State private var photoItems: [PhotosPickerItem] = []
    @State private var selectedPhotoData: [Data] = []
    let prefilledEmail: String
    let prefilledProfile: UserProfile?
    let onComplete: (UserProfile, [Data]) -> Void

    init(
        prefilledEmail: String = "",
        prefilledProfile: UserProfile? = nil,
        onComplete: @escaping (UserProfile, [Data]) -> Void
    ) {
        self.prefilledEmail = prefilledEmail
        self.prefilledProfile = prefilledProfile
        self.onComplete = onComplete
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Bilder") {
                    PhotosPicker(
                        selection: $photoItems,
                        maxSelectionCount: 8,
                        matching: .images
                    ) {
                        Label("Bilder waehlen", systemImage: "photo.on.rectangle.angled")
                    }
                    Text("Mindestens 3, maximal 8 Bilder. KI-generierte Bilder sind nicht erlaubt.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    Text("Ausgewaehlt: \(viewModel.photoCount)/8")
                        .font(.subheadline.weight(.semibold))
                }
                .disabled(viewModel.isEditMode)

                Section("Persoenliche Pflichtdaten") {
                    TextField("Vorname", text: $viewModel.firstName)
                        .disabled(viewModel.isEditMode)
                    TextField("Name", text: $viewModel.lastName)
                        .disabled(viewModel.isEditMode)
                    TextField("E-Mail", text: $viewModel.email)
                        .textInputAutocapitalization(.never)
                        .keyboardType(.emailAddress)
                        .disabled(viewModel.isEditMode)
                    TextField("Telefonnummer", text: $viewModel.phoneNumber)
                        .keyboardType(.phonePad)
                        .disabled(viewModel.isEditMode)
                    Stepper("Groesse: \(viewModel.heightCm) cm", value: $viewModel.heightCm, in: 120...230)
                        .disabled(viewModel.isEditMode)
                    Stepper("Gewicht: \(viewModel.weightKg) kg", value: $viewModel.weightKg, in: 35...300)
                        .disabled(viewModel.isEditMode)
                    DatePicker("Geburtsdatum", selection: $viewModel.birthDate, in: ...Date(), displayedComponents: .date)
                        .disabled(viewModel.isEditMode)
                    TextField("Geburtsort", text: $viewModel.birthPlace)
                        .disabled(viewModel.isEditMode)
                    TextField("PLZ", text: $viewModel.postalCode)
                        .keyboardType(.numberPad)
                        .disabled(viewModel.isEditMode)
                    TextField("Wohnort", text: $viewModel.city)
                        .disabled(viewModel.isEditMode)
                    TextField("Strasse und Hausnummer", text: $viewModel.streetAndHouseNumber)
                        .disabled(viewModel.isEditMode)
                }

                if viewModel.isEditMode {
                    Section {
                        Text("Pflichtangaben und Bilder bleiben nach der Registrierung gesperrt. Aenderbar sind nur freiwillige Profilangaben.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }

                Section(viewModel.isEditMode ? "Bearbeitbare Profilangaben" : "Matching") {
                    Picker("Geschlecht", selection: $viewModel.gender) {
                        ForEach(Gender.allCases) { gender in
                            Text(gender.title).tag(gender)
                        }
                    }
                    .disabled(viewModel.isEditMode)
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

                Section("Hobbys (mind. 5, max. 10)") {
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                        ForEach(HobbyOption.allCases) { hobby in
                            HobbyChip(
                                hobby: hobby,
                                isSelected: viewModel.selectedHobbies.contains(hobby)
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
                            TraitChip(
                                trait: trait,
                                isSelected: viewModel.selectedPersonalityTraits.contains(trait)
                            ) {
                                viewModel.togglePersonalityTrait(trait)
                            }
                        }
                    }
                    Text("Ausgewaehlt: \(viewModel.selectedPersonalityTraits.count)/5")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                Section("Persoenliche Beschreibung") {
                    TextField("Beschreibe dich (max. 1000 Zeichen)", text: $viewModel.bio, axis: .vertical)
                        .lineLimit(5...12)
                    HStack {
                        Spacer()
                        Text(bioCounterText)
                            .font(.footnote)
                            .foregroundStyle(bioCounterColor)
                    }
                }

                Section("Wichtige Hinweise") {
                    Toggle("Ich bestaetige: Die hochgeladenen Bilder sind nicht KI-generiert.", isOn: $viewModel.hasConfirmedNoAIImages)
                    Toggle("Ich habe verstanden: Ausweisbezogene Daten werden spaeter verifiziert, fehlerhafte Angaben koennen automatisch korrigiert werden und sind spaeter nur ueber Admin aenderbar.", isOn: $viewModel.hasAcceptedPrivacyNotice)
                    Text("Datenspeicherung: Diese Daten werden nicht auf unseren Servern gespeichert, sondern nur lokal auf diesem Endgeraet. Wir stellen lediglich die Plattform bereit.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                Section {
                    Button(viewModel.isEditMode ? "Aenderungen speichern" : "Profil speichern") {
                        onComplete(viewModel.buildProfile(), selectedPhotoData)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .frame(maxWidth: .infinity)
                    .disabled(!viewModel.canSave)
                }
            }
            .navigationTitle(viewModel.isEditMode ? "Profil bearbeiten" : "Profil erstellen")
            .onChange(of: photoItems) { _, newItems in
                Task {
                    let loadedData = await loadPhotoData(from: newItems)
                    selectedPhotoData = loadedData
                    viewModel.updatePhotoCount(loadedData.count)
                }
            }
            .onAppear {
                viewModel.setRegistrationEmail(prefilledEmail)
                if let prefilledProfile {
                    viewModel.applyExistingProfile(prefilledProfile)
                }
            }
            .onChange(of: viewModel.bio) { _, _ in
                viewModel.enforceBioLimit()
            }
            .onChange(of: viewModel.postalCode) { _, _ in
                viewModel.normalizePostalCode()
            }
            .onChange(of: viewModel.phoneNumber) { _, _ in
                viewModel.normalizePhoneNumber()
            }
        }
    }
}

private extension ProfileSetupView {
    var bioCounterText: String {
        String(viewModel.bio.count) + "/1000"
    }

    var bioCounterColor: Color {
        viewModel.bio.count <= 1000 ? .secondary : .red
    }

    func loadPhotoData(from items: [PhotosPickerItem]) async -> [Data] {
        var result: [Data] = []
        for item in items {
            if let data = try? await item.loadTransferable(type: Data.self) {
                result.append(data)
            }
        }
        return result
    }
}

private struct HobbyChip: View {
    let hobby: HobbyOption
    let isSelected: Bool
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            Text(hobby.title)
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
        isSelected ? Color.teal.opacity(0.2) : Color(.secondarySystemBackground)
    }

    private var borderColor: Color {
        isSelected ? .teal : .clear
    }
}

private struct TraitChip: View {
    let trait: PersonalityTrait
    let isSelected: Bool
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            Text(trait.title)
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
        isSelected ? Color.orange.opacity(0.18) : Color(.secondarySystemBackground)
    }

    private var borderColor: Color {
        isSelected ? .orange : .clear
    }
}

#Preview {
    ProfileSetupView { _, _ in }
}
