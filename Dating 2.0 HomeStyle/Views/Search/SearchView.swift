import SwiftUI
import UIKit

struct SearchView: View {
    let profiles: [UserProfile]
    let requiredGender: Gender
    let currentUserVerificationStatus: VerificationStatus

    @StateObject private var viewModel: SearchViewModel
    @State private var isFilterExpanded = false
    @State private var filterSaved = false

    init(profiles: [UserProfile], requiredGender: Gender, currentUserVerificationStatus: VerificationStatus) {
        self.profiles = profiles
        self.requiredGender = requiredGender
        self.currentUserVerificationStatus = currentUserVerificationStatus
        _viewModel = StateObject(wrappedValue: SearchViewModel(profiles: profiles, requiredGender: requiredGender))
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
                                ProfileDetailView(profile: profile, currentUserVerificationStatus: currentUserVerificationStatus)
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
        .onAppear {
            viewModel.setProfiles(profiles)
        }
        .onChange(of: profiles) { _, newProfiles in
            viewModel.setProfiles(newProfiles)
        }
    }

    private var activeFilterCount: Int {
        var n = 0
        if viewModel.minAge != 15 || viewModel.maxAge != 70          { n += 1 }
        if viewModel.minHeightCm != 140 || viewModel.maxHeightCm != 220 { n += 1 }
        if viewModel.maxDistanceKm != 200                            { n += 1 }
        if viewModel.selectedZodiacSign != nil                       { n += 1 }
        if !viewModel.cityQuery.isEmpty                              { n += 1 }
        if !viewModel.occupationQuery.isEmpty                        { n += 1 }
        if viewModel.verifiedOnly                                    { n += 1 }
        if !viewModel.selectedHobbies.isEmpty                        { n += 1 }
        if !viewModel.selectedTraits.isEmpty                         { n += 1 }
        return n
    }

    private var filterSection: some View {
        VStack(alignment: .leading, spacing: 10) {

            // ── Einklappbarer Header ──────────────────────────────────
            Button {
                withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                    isFilterExpanded.toggle()
                }
            } label: {
                HStack(spacing: 8) {
                    Text("Filter")
                        .font(.headline)
                        .foregroundStyle(.primary)
                    Spacer()
                    if !isFilterExpanded && activeFilterCount > 0 {
                        Text("\(activeFilterCount) aktiv")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.white)
                            .padding(.vertical, 3)
                            .padding(.horizontal, 8)
                            .background(Color.teal, in: Capsule())
                    }
                    Image(systemName: isFilterExpanded ? "chevron.up" : "chevron.down")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
            }
            .buttonStyle(.plain)

            // ── Filterinhalt ──────────────────────────────────────────
            if isFilterExpanded {

                VStack(alignment: .leading, spacing: 8) {
                    Text("Alter: \(viewModel.minAge)–\(viewModel.maxAge)")
                        .font(.subheadline)
                    HStack {
                        Slider(value: Binding(
                            get: { Double(viewModel.minAge) },
                            set: { viewModel.minAge = Int($0) }
                        ), in: 15...Double(viewModel.maxAge), step: 1)
                        Slider(value: Binding(
                            get: { Double(viewModel.maxAge) },
                            set: { viewModel.maxAge = Int($0) }
                        ), in: Double(viewModel.minAge)...70, step: 1)
                    }
                }

                VStack(alignment: .leading, spacing: 8) {
                    Text("Größe: \(viewModel.minHeightCm)–\(viewModel.maxHeightCm) cm")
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

                HStack {
                    Text("Angezeigt")
                        .font(.subheadline)
                    Spacer()
                    Text(viewModel.requiredGender.title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Color(red: 0.90, green: 0.22, blue: 0.38))
                        .padding(.vertical, 6)
                        .padding(.horizontal, 10)
                        .background(Color(red: 0.90, green: 0.22, blue: 0.38).opacity(0.10), in: Capsule())
                }

                TextField("Ort suchen", text: $viewModel.cityQuery)
                    .textInputAutocapitalization(.words)
                    .padding(12)
                    .background(Color(.systemBackground), in: RoundedRectangle(cornerRadius: 12))

                TextField("Beruf suchen", text: $viewModel.occupationQuery)
                    .textInputAutocapitalization(.words)
                    .padding(12)
                    .background(Color(.systemBackground), in: RoundedRectangle(cornerRadius: 12))

                VStack(alignment: .leading, spacing: 8) {
                    Text("Sternzeichen")
                        .font(.subheadline)
                    ZodiacTileGrid(selectedSign: $viewModel.selectedZodiacSign)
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

                // ── Aktionsleiste ─────────────────────────────────────
                HStack {
                    Button("Zurücksetzen") {
                        viewModel.resetFilters()
                        filterSaved = false
                    }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.red)

                    Spacer()

                    Button {
                        viewModel.saveFilters()
                        filterSaved = true
                        Task {
                            try? await Task.sleep(for: .seconds(2))
                            filterSaved = false
                        }
                    } label: {
                        Label(
                            filterSaved ? "Gespeichert" : "Speichern",
                            systemImage: filterSaved ? "checkmark.circle.fill" : "square.and.arrow.down"
                        )
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(filterSaved ? .green : .teal)
                        .contentTransition(.symbolEffect(.replace))
                    }
                }
            }
        }
        .padding(14)
        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 18))
    }
}

private struct ProfileCardView: View {
    let profile: UserProfile
    @State private var localImage: UIImage?

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            Group {
                if let localImage {
                    Image(uiImage: localImage)
                        .resizable()
                        .scaledToFill()
                } else if let remoteImageURL = URL(string: profile.remoteImageURL), !profile.remoteImageURL.isEmpty {
                    AsyncImage(url: remoteImageURL) { phase in
                        if let image = phase.image {
                            image
                                .resizable()
                                .scaledToFill()
                        } else {
                            fallbackArtwork
                        }
                    }
                } else {
                    fallbackArtwork
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: 300)
            .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))

            LinearGradient(
                colors: [Color.clear, Color.black.opacity(0.10), Color.black.opacity(0.72)],
                startPoint: .top,
                endPoint: .bottom
            )
            .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))

            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    statusBadge(title: profile.verificationStatus.title, tint: profile.verificationStatus == .verified ? .green : .orange)
                    Spacer()
                    statusBadge(title: "\(profile.distanceKm) km", tint: .white.opacity(0.22))
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text("\(profile.firstName.isEmpty ? profile.name : profile.firstName), \(profile.age)")
                        .font(.title3.weight(.bold))
                        .foregroundStyle(.white)
                    Text("\(profile.city) · \(profile.heightCm) cm · \(profile.weightKg) kg · \(profile.zodiacSign)")
                        .font(.subheadline)
                        .foregroundStyle(.white.opacity(0.88))
                    Text(profile.searchingFor.isEmpty ? profile.shortDescription : profile.searchingFor)
                        .font(.footnote)
                        .foregroundStyle(.white.opacity(0.88))
                        .lineLimit(2)
                }

                HStack(spacing: 8) {
                    miniPill(text: profile.gender.title)
                    if !profile.occupation.isEmpty {
                        miniPill(text: profile.occupation)
                    }
                }

                Text("Profil ansehen")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
            }
            .padding(18)
        }
        .overlay(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .stroke(Color.white.opacity(0.32), lineWidth: 1)
        )
        .shadow(color: Color.black.opacity(0.10), radius: 16, x: 0, y: 10)
        .onAppear {
            localImage = LocalProfileStorage().loadFirstImage(for: profile)
        }
    }

    private func statusBadge(title: String, tint: Color) -> some View {
        Text(title)
            .font(.caption.weight(.bold))
            .foregroundStyle(.white)
            .padding(.vertical, 6)
            .padding(.horizontal, 10)
            .background(tint, in: Capsule())
    }

    private var fallbackArtwork: some View {
        ZStack {
            LinearGradient(
                colors: [Color.teal, Color.mint, Color.cyan.opacity(0.8)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            Image(systemName: profile.photoSystemName)
                .resizable()
                .scaledToFit()
                .foregroundStyle(.white.opacity(0.96))
                .padding(34)
        }
    }

    private func miniPill(text: String) -> some View {
        Text(text)
            .font(.caption.weight(.semibold))
            .foregroundStyle(.white)
            .padding(.vertical, 5)
            .padding(.horizontal, 9)
            .background(Color.white.opacity(0.18), in: Capsule())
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

private struct ZodiacTileGrid: View {
    @Binding var selectedSign: String?

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 68), spacing: 8)], spacing: 8) {
            // „Alle"-Kachel
            Button {
                selectedSign = nil
            } label: {
                VStack(spacing: 4) {
                    Text("✦")
                        .font(.title3)
                    Text("Alle")
                        .font(.caption2.weight(.medium))
                        .lineLimit(1)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
                .background(
                    selectedSign == nil ? Color.teal.opacity(0.18) : Color(.systemBackground),
                    in: RoundedRectangle(cornerRadius: 10)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 10)
                        .stroke(selectedSign == nil ? Color.teal : Color.clear, lineWidth: 1.2)
                )
            }
            .buttonStyle(.plain)

            ForEach(SearchViewModel.allZodiacSigns, id: \.name) { sign in
                let isSelected = selectedSign == sign.name
                Button {
                    selectedSign = isSelected ? nil : sign.name
                } label: {
                    VStack(spacing: 4) {
                        Text(sign.symbol)
                            .font(.title3)
                        Text(sign.name)
                            .font(.caption2.weight(.medium))
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    .background(
                        isSelected ? Color.teal.opacity(0.18) : Color(.systemBackground),
                        in: RoundedRectangle(cornerRadius: 10)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 10)
                            .stroke(isSelected ? Color.teal : Color.clear, lineWidth: 1.2)
                    )
                }
                .buttonStyle(.plain)
            }
        }
    }
}

#Preview {
    NavigationStack {
        SearchView(profiles: [UserProfile(id: UUID(), name: "Vorschau", age: 30, city: "Hamburg", gender: .female, seekingGender: .male, searchingFor: "Freundschaft", bio: "Vorschauprofil", interests: [], hobbies: [], personalityTraits: [], occupation: "", photoSystemName: "person.crop.square.fill", verificationStatus: .verified, distanceKm: 12)], requiredGender: .female, currentUserVerificationStatus: .verified)
    }
}
