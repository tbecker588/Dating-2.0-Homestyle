import SwiftUI

struct SearchView: View {
    @StateObject private var viewModel: SearchViewModel

    init(profiles: [UserProfile]) {
        _viewModel = StateObject(wrappedValue: SearchViewModel(profiles: profiles))
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                filterSection

                if viewModel.filteredProfiles.isEmpty {
                    ContentUnavailableView(
                        "Keine Treffer",
                        systemImage: "person.2.slash",
                        description: Text("Passe die Filter an, um mehr Singles zu sehen.")
                    )
                    .padding(.top, 32)
                } else {
                    LazyVStack(spacing: 14) {
                        ForEach(viewModel.filteredProfiles) { profile in
                            NavigationLink {
                                ProfileDetailView(profile: profile)
                            } label: {
                                ProfileCardView(profile: profile)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 12)
            .padding(.bottom, 24)
        }
        .navigationTitle("Singles entdecken")
        .background(Color(.systemGroupedBackground))
    }

    private var filterSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Filter")
                    .font(.headline)
                Spacer()
                Button("Zuruecksetzen") {
                    viewModel.resetFilters()
                }
                .font(.subheadline.weight(.semibold))
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("Alter: \(viewModel.minAge)-\(viewModel.maxAge)")
                    .font(.subheadline)
                HStack {
                    Slider(value: Binding(
                        get: { Double(viewModel.minAge) },
                        set: { viewModel.minAge = Int($0) }
                    ), in: 18...Double(viewModel.maxAge), step: 1)
                    Slider(value: Binding(
                        get: { Double(viewModel.maxAge) },
                        set: { viewModel.maxAge = Int($0) }
                    ), in: Double(viewModel.minAge)...70, step: 1)
                }
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("Groesse: \(viewModel.minHeightCm)-\(viewModel.maxHeightCm) cm")
                    .font(.subheadline)
                HStack {
                    Slider(value: Binding(
                        get: { Double(viewModel.minHeightCm) },
                        set: { viewModel.minHeightCm = Int($0) }
                    ), in: 140...Double(viewModel.maxHeightCm), step: 1)
                    Slider(value: Binding(
                        get: { Double(viewModel.maxHeightCm) },
                        set: { viewModel.maxHeightCm = Int($0) }
                    ), in: Double(viewModel.minHeightCm)...220, step: 1)
                }
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("Entfernung bis \(viewModel.maxDistanceKm) km")
                    .font(.subheadline)
                Slider(value: Binding(
                    get: { Double(viewModel.maxDistanceKm) },
                    set: { viewModel.maxDistanceKm = Int($0) }
                ), in: 1...200, step: 1)
            }

            Picker("Geschlecht", selection: $viewModel.selectedGender) {
                Text("Alle").tag(Gender?.none)
                ForEach(Gender.allCases) { gender in
                    Text(gender.title).tag(Optional(gender))
                }
            }
            .pickerStyle(.segmented)

            TextField("Ort suchen", text: $viewModel.cityQuery)
                .textInputAutocapitalization(.words)
                .padding(12)
                .background(Color(.systemBackground), in: RoundedRectangle(cornerRadius: 12))

            TextField("Beruf suchen", text: $viewModel.occupationQuery)
                .textInputAutocapitalization(.words)
                .padding(12)
                .background(Color(.systemBackground), in: RoundedRectangle(cornerRadius: 12))

            Picker("Sternzeichen", selection: $viewModel.selectedZodiacSign) {
                Text("Alle").tag(String?.none)
                ForEach(viewModel.availableZodiacSigns, id: \.self) { sign in
                    Text(sign).tag(Optional(sign))
                }
            }

            Picker("Bindungsstil", selection: $viewModel.selectedAttachmentStyle) {
                Text("Alle").tag(AttachmentStyle?.none)
                ForEach(AttachmentStyle.allCases) { style in
                    Text(style.title).tag(Optional(style))
                }
            }

            Toggle("Nur verifizierte Profile", isOn: $viewModel.verifiedOnly)

            VStack(alignment: .leading, spacing: 8) {
                Text("Hobbies")
                    .font(.subheadline)
                ChipGrid(
                    titles: HobbyOption.allCases.map(\.title),
                    selectedTitles: Set(viewModel.selectedHobbies.map(\.title)),
                    onTap: { title in
                        guard let hobby = HobbyOption.allCases.first(where: { $0.title == title }) else { return }
                        viewModel.toggleHobby(hobby)
                    }
                )
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("Charaktereigenschaften")
                    .font(.subheadline)
                ChipGrid(
                    titles: PersonalityTrait.allCases.map(\.title),
                    selectedTitles: Set(viewModel.selectedTraits.map(\.title)),
                    onTap: { title in
                        guard let trait = PersonalityTrait.allCases.first(where: { $0.title == title }) else { return }
                        viewModel.toggleTrait(trait)
                    }
                )
            }
        }
        .padding(14)
        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 18))
    }
}

private struct ProfileCardView: View {
    let profile: UserProfile

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: profile.photoSystemName)
                .resizable()
                .scaledToFit()
                .frame(width: 72, height: 72)
                .padding(8)
                .foregroundStyle(.white)
                .background(Color.teal.gradient, in: RoundedRectangle(cornerRadius: 14))

            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("\(profile.name), \(profile.age)")
                        .font(.headline)
                    Spacer()
                    Text("\(profile.distanceKm) km")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Text(profile.city)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

                Text("\(profile.heightCm) cm · \(profile.zodiacSign) · \(profile.occupation)")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Text("\(profile.attachmentStyle.title) · \(profile.verificationStatus.title)")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Text(profile.shortDescription)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)

                Text("Profil ansehen")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.teal)
                    .padding(.top, 2)
            }
        }
        .padding(14)
        .background(Color(.systemBackground), in: RoundedRectangle(cornerRadius: 18))
    }
}

private struct ChipGrid: View {
    let titles: [String]
    let selectedTitles: Set<String>
    let onTap: (String) -> Void

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 110), spacing: 8)], spacing: 8) {
            ForEach(titles, id: \.self) { title in
                Button {
                    onTap(title)
                } label: {
                    Text(title)
                        .font(.caption.weight(.medium))
                        .padding(.vertical, 8)
                        .padding(.horizontal, 10)
                        .frame(maxWidth: .infinity)
                        .background(
                            selectedTitles.contains(title) ? Color.teal.opacity(0.18) : Color(.systemBackground),
                            in: RoundedRectangle(cornerRadius: 10)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 10)
                                .stroke(selectedTitles.contains(title) ? Color.teal : Color.clear, lineWidth: 1.2)
                        )
                }
                .buttonStyle(.plain)
            }
        }
    }
}

#Preview {
    NavigationStack {
        SearchView(profiles: MockProfiles.singles)
    }
}
