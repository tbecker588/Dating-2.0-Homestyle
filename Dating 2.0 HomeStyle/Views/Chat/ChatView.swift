import Combine
import SwiftUI

struct ChatView: View {
    @EnvironmentObject private var unlockManager: UnlockContactManager
    @StateObject private var viewModel: ChatViewModel
    @State private var unlockMessage = ""
    @State private var showingContactReleaseSheet = false
    @State private var keepsIncomingRequestContext: Bool
    let profile: UserProfile

    init(profile: UserProfile, initialIncomingRequest: Bool = false) {
        self.profile = profile
        _viewModel = StateObject(wrappedValue: ChatViewModel(contact: profile))
        _keepsIncomingRequestContext = State(initialValue: initialIncomingRequest)
    }

    private var showsIncomingRequestActions: Bool {
        keepsIncomingRequestContext || unlockManager.isIncomingPending(contactID: profile.id)
    }

    var body: some View {
        VStack(spacing: 0) {
            if unlockManager.isUnlocked(contactID: profile.id), let sharedContactInfo = unlockManager.sharedContactInfo(for: profile) {
                HStack {
                    Image(systemName: "person.crop.circle.badge.checkmark")
                        .foregroundColor(.teal)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Kontaktdaten freigegeben")
                            .font(.subheadline.bold())
                        if let email = sharedContactInfo.email {
                            Text("E-Mail: \(email)")
                                .font(.footnote)
                                .foregroundColor(.secondary)
                        }
                        if let phoneNumber = sharedContactInfo.phoneNumber {
                            Text("Telefon: \(phoneNumber)")
                                .font(.footnote)
                                .foregroundColor(.secondary)
                        }
                    }
                    Spacer()
                }
                .padding(10)
                .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 12))
                .padding(.horizontal)
            } else {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 10) {
                        Image(systemName: "lock.fill")
                            .foregroundStyle(.orange)
                        Text("Kontaktdaten bleiben privat, bis beide eine Kontaktanfrage bestaetigen.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                        Spacer()
                    }

                    if showsIncomingRequestActions {
                        HStack(spacing: 8) {
                            Button("Ablehnen") {
                                Task {
                                    let didDecline = await unlockManager.declineIncomingUnlock(profile: profile)
                                    if didDecline {
                                        keepsIncomingRequestContext = false
                                    }
                                    unlockMessage = didDecline ? "Kontaktanfrage abgelehnt. Der reservierte Token wurde der anderen Person zurueckgegeben." : "Die Kontaktanfrage konnte gerade nicht serverseitig abgelehnt werden."
                                }
                            }
                            .buttonStyle(.bordered)

                            Button("Kontaktdaten freigeben") {
                                if unlockManager.availableContactReleaseInfo() == nil {
                                    unlockMessage = "Bitte hinterlege zuerst eine gueltige E-Mail-Adresse oder Telefonnummer in deinem Profil."
                                } else {
                                    showingContactReleaseSheet = true
                                }
                            }
                            .buttonStyle(.borderedProminent)
                        }
                    } else if unlockManager.isPending(contactID: profile.id) {
                        Text("Kontaktanfrage laeuft. 1 Token ist fuer diese Anfrage reserviert.")
                            .font(.footnote)
                            .foregroundStyle(.orange)
                    } else {
                        Button {
                            Task {
                                let result = await unlockManager.requestUnlock(profile: profile, targetVerificationStatus: profile.effectiveVerificationStatus)
                                switch result {
                                case .requestSent:
                                    unlockMessage = "Kontaktanfrage gesendet. 1 Token wurde serverseitig reserviert."
                                case .noTokens:
                                    switch await unlockManager.purchaseTokenPack() {
                                    case .purchased(let grantedTokens):
                                        let amount = grantedTokens > 0 ? grantedTokens : 10
                                        unlockMessage = "\(amount) Token wurden ueber Apple In-App-Kauf gutgeschrieben. Kontaktfreigabe kostet 1 Token."
                                    case .pending:
                                        unlockMessage = "Der Kauf wartet noch auf Apple-Bestaetigung."
                                    case .cancelled:
                                        unlockMessage = "Der Kauf wurde abgebrochen."
                                    case .failed(let message):
                                        unlockMessage = message
                                    }
                                case .alreadyRequested:
                                    unlockMessage = "Die Kontaktanfrage wurde bereits gesendet."
                                case .unlocked:
                                    unlockMessage = "Kontaktdaten sind bereits freigeschaltet."
                                case .requiresVerification:
                                    unlockMessage = "Kontaktanfragen sind erst moeglich, wenn beide Profile verifiziert sind."
                                case .syncFailed:
                                    unlockMessage = "Die Kontaktanfrage konnte gerade nicht serverseitig gespeichert werden."
                                case .missingContactData:
                                    unlockMessage = "Bitte hinterlege zuerst eine gueltige E-Mail-Adresse oder Telefonnummer in deinem Profil."
                                }
                            }
                        } label: {
                            Label(unlockManager.tokenBalance > 0 ? "Kontaktdaten anfragen - 1 Token" : "Token kaufen", systemImage: "person.crop.circle.badge.checkmark")
                                .font(.footnote.weight(.semibold))
                        }
                        .buttonStyle(.borderedProminent)
                    }

                    if !unlockMessage.isEmpty {
                        Text(unlockMessage)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(10)
                .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 12))
                .padding(.horizontal)
            }

            if !viewModel.errorMessage.isEmpty {
                HStack(spacing: 10) {
                    Image(systemName: "info.circle.fill")
                        .foregroundStyle(.orange)
                    Text(viewModel.errorMessage)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    Spacer()
                }
                .padding(10)
                .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 12))
                .padding(.horizontal)
                .padding(.top, 8)
            }

            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(spacing: 10) {
                        if viewModel.isLoading && viewModel.messages.isEmpty {
                            ProgressView("Nachrichten werden geladen")
                                .frame(maxWidth: .infinity, alignment: .center)
                                .padding(.top, 24)
                        }

                        ForEach(viewModel.messages) { message in
                            HStack {
                                if message.sender == .me { Spacer() }

                                Text(message.text)
                                    .padding(.vertical, 10)
                                    .padding(.horizontal, 12)
                                    .foregroundStyle(message.sender == .me ? .white : .primary)
                                    .background(
                                        message.sender == .me ? Color.teal : Color(.secondarySystemBackground),
                                        in: RoundedRectangle(cornerRadius: 14)
                                    )
                                    .frame(maxWidth: 280, alignment: message.sender == .me ? .trailing : .leading)

                                if message.sender == .other { Spacer() }
                            }
                            .id(message.id)
                        }
                    }
                    .padding(16)
                }
                .refreshable {
                    await unlockManager.refreshStateFromCurrentSession()
                    await viewModel.loadMessages()
                }
                .onChange(of: viewModel.messages.count) {
                    if let lastID = viewModel.messages.last?.id {
                        withAnimation {
                            proxy.scrollTo(lastID, anchor: .bottom)
                        }
                    }
                }
            }

            Divider()

            HStack(spacing: 10) {
                TextField("Nachricht schreiben", text: $viewModel.draftMessage)
                    .padding(12)
                    .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 12))

                Button("Senden") {
                    Task {
                        await viewModel.sendMessage()
                    }
                }
                .buttonStyle(.borderedProminent)
                .disabled(viewModel.isSending)
            }
            .padding(12)
            .background(Color(.systemBackground))
        }
        .navigationTitle(profile.name)
        .navigationBarTitleDisplayMode(.inline)
        .task {
            await unlockManager.refreshStateFromCurrentSession()
            await viewModel.loadMessages()
            unlockManager.markChatAsRead(contactID: profile.id, messages: viewModel.messages)
            viewModel.startPolling()
        }
        .onDisappear {
            viewModel.stopPolling()
        }
        .onChange(of: viewModel.messages) { _, newMessages in
            unlockManager.markChatAsRead(contactID: profile.id, messages: newMessages)
        }
        .sheet(isPresented: $showingContactReleaseSheet) {
            if let sharedContactInfo = unlockManager.availableContactReleaseInfo() {
                ContactReleaseConfirmationSheet(sharedContactInfo: sharedContactInfo) {
                Task {
                    let result = await unlockManager.acceptIncomingUnlock(profile: profile, targetVerificationStatus: profile.effectiveVerificationStatus, sharedContactInfo: sharedContactInfo)
                    switch result {
                    case .unlocked:
                        keepsIncomingRequestContext = false
                        unlockMessage = "Kontaktdaten freigegeben."
                    case .noTokens:
                        unlockMessage = "Der Server meldet zu wenig Token. Bitte aktualisiere den Status."
                    case .alreadyRequested, .requestSent:
                        keepsIncomingRequestContext = false
                        unlockMessage = "Die Anfrage ist nicht mehr offen."
                    case .requiresVerification:
                        unlockMessage = "Kontaktfreigaben sind erst moeglich, wenn beide Profile verifiziert sind."
                    case .syncFailed:
                        unlockMessage = "Die Kontaktfreigabe konnte gerade nicht serverseitig bestaetigt werden."
                    case .missingContactData:
                        unlockMessage = "Bitte hinterlege zuerst eine gueltige E-Mail-Adresse oder Telefonnummer in deinem Profil."
                    }
                }
            }
            }
        }
    }
}

#Preview {
    NavigationStack {
        ChatView(profile: UserProfile(id: UUID(), name: "Vorschau", age: 30, city: "Hamburg", gender: .female, seekingGender: .male, searchingFor: "Freundschaft", bio: "Vorschauprofil", interests: [], hobbies: [], personalityTraits: [], occupation: "", photoSystemName: "person.crop.square.fill", verificationStatus: .verified, distanceKm: 12))
    }
}
