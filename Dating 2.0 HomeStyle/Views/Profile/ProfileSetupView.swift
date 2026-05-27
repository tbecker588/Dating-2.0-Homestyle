import SwiftUI
import PhotosUI
import UIKit

struct ProfileSetupView: View {
    @StateObject private var viewModel = ProfileSetupViewModel()
    @State private var photoItems: [PhotosPickerItem] = []
    @State private var selectedPhotoData: [Data] = []
    @State private var previewImages: [UIImage] = []
    @State private var photoPrecheckResult: PublicProfileImagePrecheckResult?
    @State private var isRunningPhotoPrecheck = false
    private let photoPrecheckService = PublicProfileImagePrecheckService()
    let prefilledEmail: String
    let prefilledProfile: UserProfile?
    let onComplete: (UserProfile, [Data]) -> Void
    let onSaveImages: ([Data]) -> Void

    init(
        prefilledEmail: String = "",
        prefilledProfile: UserProfile? = nil,
        onComplete: @escaping (UserProfile, [Data]) -> Void,
        onSaveImages: @escaping ([Data]) -> Void = { _ in }
    ) {
        self.prefilledEmail = prefilledEmail
        self.prefilledProfile = prefilledProfile
        self.onComplete = onComplete
        self.onSaveImages = onSaveImages
    }

    var body: some View {
        let isEditMode = viewModel.isEditMode

        NavigationStack {
            Form {
                Section("Bilder") {
                    if !previewImages.isEmpty {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 12) {
                                ForEach(Array(previewImages.enumerated()), id: \.offset) { index, image in
                                    VStack(alignment: .leading, spacing: 6) {
                                        ZStack {
                                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                                .fill(Color(.secondarySystemBackground))

                                            Image(uiImage: image)
                                                .resizable()
                                                .scaledToFit()
                                                .frame(width: 96, height: 128)
                                        }
                                        .frame(width: 96, height: 128)
                                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))

                                        Text("Bild \(index + 1)")
                                            .font(.footnote.weight(.semibold))
                                    }
                                }
                            }
                            .padding(.vertical, 4)
                        }
                    }

                    PhotosPicker(
                        selection: $photoItems,
                        maxSelectionCount: 3,
                        matching: .images
                    ) {
                        Label(isEditMode ? "Bilder ersetzen" : "Bilder waehlen", systemImage: "photo.on.rectangle.angled")
                    }

                    if isEditMode {
                        Text("Neue Auswahl ersetzt die bisher gespeicherten Profilbilder und wird erneut zu PocketBase hochgeladen.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }

                    Text("Genau 3 Bilder. KI-generierte Bilder, Gruppenfotos und unscharfe Bilder sind nicht erlaubt.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)

                    Text("Ausgewaehlt: \(viewModel.photoCount)/3")
                        .font(.subheadline.weight(.semibold))

                    if isRunningPhotoPrecheck {
                        ProgressView("Bilder werden geprueft …")
                    }

                    if let photoPrecheckResult {
                        ForEach(photoPrecheckResult.summaries, id: \.self) { summary in
                            Label(summary, systemImage: photoPrecheckResult.isApproved ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                                .font(.footnote)
                                .foregroundStyle(photoPrecheckResult.isApproved ? .green : .orange)
                        }
                    }

                    if isEditMode {
                        Button("Nur Bilder speichern") {
                            onSaveImages(selectedPhotoData)
                        }
                        .buttonStyle(.borderedProminent)
                        .frame(maxWidth: .infinity)
                        .disabled(!canSaveImagesSeparately)
                    }
                }

                Section("Profil") {
                    TextField("Anzeigename", text: $viewModel.displayName)
                    TextField("Vorname", text: $viewModel.firstName)
                    TextField("Nachname privat", text: $viewModel.lastName)
                    LabeledContent("Alter") {
                        Text("\(viewModel.ageValue)")
                            .foregroundStyle(.secondary)
                    }
                    DatePicker("Geburtsdatum", selection: $viewModel.birthDate, in: ...viewModel.latestAllowedBirthDate, displayedComponents: .date)
                    TextField("Geburtsort", text: $viewModel.birthPlace)
                    Stepper("Groesse: \(viewModel.heightCm) cm", value: $viewModel.heightCm, in: 120...230)
                    Stepper("Gewicht: \(viewModel.weightKg) kg", value: $viewModel.weightKg, in: 35...300)
                    Picker("Kinder", selection: $viewModel.hasChildren) {
                        Text("Bitte waehlen").tag(Optional<Bool>.none)
                        Text("Ja").tag(Optional(true))
                        Text("Nein").tag(Optional(false))
                    }
                    TextField("Stadt", text: $viewModel.city)
                }

                Section("Matching") {
                    Picker("Geschlecht", selection: $viewModel.gender) {
                        ForEach(Gender.allCases) { gender in
                            Text(gender.title).tag(gender)
                        }
                    }
                    Picker("Gesuchtes Geschlecht", selection: $viewModel.seekingGender) {
                        ForEach(Gender.allCases) { gender in
                            Text(gender.title).tag(gender)
                        }
                    }
                    Picker("Suche nach", selection: $viewModel.searchingFor) {
                        ForEach(ProfileSetupViewModel.searchingForOptions, id: \.self) { option in
                            Text(option).tag(option)
                        }
                    }
                    TextField("Beruf", text: $viewModel.occupation)
                    TextField("Beschreibe dich (max. 1000 Zeichen)", text: $viewModel.bio, axis: .vertical)
                        .lineLimit(5...12)
                }

                Section("Hobbys (3 bis 6)") {
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                        ForEach(HobbyOption.allCases) { hobby in
                            HobbyChip(
                                hobby: hobby,
                                isSelected: viewModel.selectedHobbies.contains(hobby),
                                onTap: { viewModel.toggleHobby(hobby) }
                            )
                        }
                    }

                    Text("Ausgewaehlt: \(viewModel.selectedHobbies.count)/6")
                        .font(.footnote)
                        .foregroundStyle((3...6).contains(viewModel.selectedHobbies.count) ? .green : .secondary)
                }

                Section("Charaktereigenschaften (3 bis 6)") {
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                        ForEach(PersonalityTrait.allCases) { trait in
                            TraitChip(
                                trait: trait,
                                isSelected: viewModel.selectedPersonalityTraits.contains(trait),
                                onTap: { viewModel.togglePersonalityTrait(trait) }
                            )
                        }
                    }

                    Text("Ausgewaehlt: \(viewModel.selectedPersonalityTraits.count)/6")
                        .font(.footnote)
                        .foregroundStyle((3...6).contains(viewModel.selectedPersonalityTraits.count) ? .green : .secondary)
                }

                Section("Privater Kontakt") {
                    TextField("Private E-Mail", text: $viewModel.email)
                        .textInputAutocapitalization(.never)
                        .keyboardType(.emailAddress)
                    TextField("Private Telefonnummer", text: $viewModel.phoneNumber)
                        .keyboardType(.phonePad)
                    TextField("PLZ", text: $viewModel.postalCode)
                        .keyboardType(.numberPad)
                    TextField("Strasse", text: $viewModel.street)
                    TextField("Nr.", text: $viewModel.houseNumber)
                    Picker("Bevorzugter Kontakt", selection: $viewModel.preferredContact) {
                        ForEach(UserProfile.ContactMethod.allCases) { method in
                            Text(method.title).tag(method)
                        }
                    }
                }

                Section("Hinweise") {
                    HStack {
                        Spacer()
                        Text(bioCounterText)
                            .font(.footnote)
                            .foregroundStyle(bioCounterColor)
                    }
                    Text("Datenspeicherung: Oeffentliche Profilbilder werden lokal zwischengespeichert und fuer dein Profil auf den Server hochgeladen. Verifizierungsbilder bleiben davon getrennt.")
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
                    .disabled(!canSubmit)
                }
            }
            .navigationTitle(viewModel.isEditMode ? "Profil bearbeiten" : "Profil erstellen")
            .interactiveDismissDisabled(!viewModel.isEditMode && !prefilledEmail.isEmpty && prefilledProfile == nil)
            .onChange(of: photoItems) { _, newItems in
                Task {
                    let loadedData = await loadPhotoData(from: newItems)
                    selectedPhotoData = loadedData
                    previewImages = loadPreviewImages(from: loadedData)
                    viewModel.updatePhotoCount(loadedData.count)
                    await runPhotoPrecheck(for: loadedData)
                }
            }
            .onAppear {
                viewModel.setRegistrationEmail(prefilledEmail)
                if let prefilledProfile {
                    viewModel.applyExistingProfile(prefilledProfile)
                    let existingImages = LocalProfileStorage().loadImages(for: prefilledProfile)
                    previewImages = existingImages
                    if existingImages.count >= 3 {
                        photoPrecheckResult = PublicProfileImagePrecheckResult(
                            isApproved: true,
                            summaries: ["Vorhandene Profilbilder koennen unveraendert weiterverwendet oder komplett ersetzt werden."]
                        )
                    }
                }
            }
            .onChange(of: viewModel.bio) { _, _ in
                viewModel.enforceBioLimit()
            }
            .onChange(of: viewModel.birthDate) { _, _ in
                viewModel.syncAgeWithBirthDate()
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

    var canSubmit: Bool {
        viewModel.canSave && !isRunningPhotoPrecheck && isPhotoSelectionApproved
    }

    var canSaveImagesSeparately: Bool {
        !selectedPhotoData.isEmpty && !isRunningPhotoPrecheck && photoPrecheckResult?.isApproved == true
    }

    var isPhotoSelectionApproved: Bool {
        if selectedPhotoData.isEmpty {
            return viewModel.photoCount >= 3
        }

        return photoPrecheckResult?.isApproved == true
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

    func loadPreviewImages(from data: [Data]) -> [UIImage] {
        data.compactMap(UIImage.init(data:))
    }

    func runPhotoPrecheck(for data: [Data]) async {
        guard !data.isEmpty else {
            photoPrecheckResult = nil
            return
        }

        isRunningPhotoPrecheck = true
        let result = await photoPrecheckService.analyze(data)
        isRunningPhotoPrecheck = false
        photoPrecheckResult = result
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

private struct InterestChip: View {
    let interest: InterestOption
    let isSelected: Bool
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            Text(interest.title)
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
        isSelected ? Color.indigo.opacity(0.18) : Color(.secondarySystemBackground)
    }

    private var borderColor: Color {
        isSelected ? .indigo : .clear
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
