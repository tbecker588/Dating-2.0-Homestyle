import SwiftUI
import PhotosUI
import UIKit
import AVFoundation
import VisionKit

struct VerificationCenterView: View {
    let profile: UserProfile
    let onSubmit: (Data, Data, Data, Data, VerificationPrecheckResult) async -> String?
    let onMarkVerifiedForTesting: () async -> String?

    @Environment(\.dismiss) private var dismiss

    @State private var frontItem: PhotosPickerItem?
    @State private var backItem: PhotosPickerItem?
    @State private var hologramItem: PhotosPickerItem?
    @State private var selfieItem: PhotosPickerItem?

    @State private var frontData: Data?
    @State private var backData: Data?
    @State private var hologramData: Data?
    @State private var selfieData: Data?

    @State private var currentStatus: VerificationStatus
    @State private var feedbackText = ""
    @State private var isErrorFeedback = false
    @State private var precheckDetails: [String] = []
    @State private var didPrecheckPass = false
    @State private var isSubmitting = false
    @State private var slotFeedback: [VerificationPrecheckService.DocumentSlot: VerificationCaptureFeedback] = [:]
    @State private var activeInputSlot: VerificationPrecheckService.DocumentSlot?
    @State private var showingCamera = false
    @State private var showingDocumentScanner = false

    private let storage = VerificationDocumentStorage()
    private let precheckService = VerificationPrecheckService()

    init(profile: UserProfile, onSubmit: @escaping (Data, Data, Data, Data, VerificationPrecheckResult) async -> String?, onMarkVerifiedForTesting: @escaping () async -> String?) {
        self.profile = profile
        self.onSubmit = onSubmit
        self.onMarkVerifiedForTesting = onMarkVerifiedForTesting
        _currentStatus = State(initialValue: profile.verificationStatus)
    }

    var body: some View {
        Form {
            Section {
                statusCard
            }

            Section("Benoetigte Bilder") {
                documentPickerCard(
                    title: "Ausweis Vorderseite",
                    subtitle: "Gut lesbar, ohne abgeschnittene Ecken.",
                    data: frontData,
                    item: $frontItem,
                    slot: .front
                )

                documentPickerCard(
                    title: "Ausweis Rueckseite",
                    subtitle: "Bitte komplett und scharf aufnehmen.",
                    data: backData,
                    item: $backItem,
                    slot: .back
                )

                documentPickerCard(
                    title: "Ausweis mit sichtbarem Hologramm",
                    subtitle: "Nahaufnahme, leicht gekippt, damit das Sicherheits-Hologramm klar sichtbar ist.",
                    data: hologramData,
                    item: $hologramItem,
                    slot: .hologram
                )

                documentPickerCard(
                    title: "Selfie",
                    subtitle: "Direkt von vorne, gut beleuchtet und ohne Filter.",
                    data: selfieData,
                    item: $selfieItem,
                    slot: .selfie
                )
            }

            Section("Hinweis") {
                Text("Bitte lade Vorderseite, Rueckseite, ein zusaetzliches Foto mit sichtbarem Hologramm und ein Selfie hoch. Wenn die automatische Pruefung erfolgreich ist, wird dein Profil direkt verifiziert. Stichproben und Rueckfragen durch den Admin sind weiterhin moeglich.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            if !precheckDetails.isEmpty {
                Section("Automatische Vorpruefung") {
                    ForEach(precheckDetails, id: \.self) { detail in
                        HStack(alignment: .top, spacing: 8) {
                            Image(systemName: didPrecheckPass ? "checkmark.circle.fill" : "xmark.octagon.fill")
                                .foregroundStyle(didPrecheckPass ? Color.green : Color.red)
                                .padding(.top, 2)
                            Text(detail)
                                .font(.footnote)
                        }
                    }
                }
            }

            Section {
                if currentStatus != .verified {
                    Button(allDocumentsPresent ? "Verifizierung absenden" : "Bitte alle 4 Bilder hochladen") {
                        Task {
                            await submitVerification()
                        }
                    }
                    .disabled(!allDocumentsPresent || isSubmitting)

                    if isSubmitting {
                        ProgressView("Verifizierung wird gesendet")
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }

                    Button("Testkonto ohne Ausweis verifizieren") {
                        Task {
                            await markVerifiedForTesting()
                        }
                    }
                    .disabled(isSubmitting)
                }

                if !feedbackText.isEmpty {
                    Text(feedbackText)
                        .font(.footnote)
                        .foregroundStyle(isErrorFeedback ? .red : .green)
                }
            }
        }
        .navigationTitle("Verifizierung")
        .sheet(isPresented: $showingDocumentScanner) {
            DocumentCameraPicker(
                onImagePicked: { image in
                    let selectedSlot = activeInputSlot
                    showingDocumentScanner = false
                    if let data = image.jpegData(compressionQuality: 0.92) {
                        Task {
                            await handleIncomingData(data, for: selectedSlot)
                        }
                    }
                    activeInputSlot = nil
                },
                onCancel: {
                    showingDocumentScanner = false
                    activeInputSlot = nil
                }
            )
            .ignoresSafeArea()
        }
        .fullScreenCover(isPresented: $showingCamera) {
            CameraImagePicker(
                title: cameraScreenTitle,
                preferredCameraPosition: preferredCameraPosition,
                onImagePicked: { image in
                    let selectedSlot = activeInputSlot
                    showingCamera = false
                    if let data = image.jpegData(compressionQuality: 0.92) {
                        Task {
                            await handleIncomingData(data, for: selectedSlot)
                        }
                    }
                    activeInputSlot = nil
                },
                onCancel: {
                    showingCamera = false
                    activeInputSlot = nil
                }
            )
        }
        .onAppear {
            loadStoredDocuments()
            evaluateStoredDocuments()
        }
        .onChange(of: frontItem) { _, newValue in
            Task {
                await loadDocumentData(from: newValue, into: .front)
            }
        }
        .onChange(of: backItem) { _, newValue in
            Task {
                await loadDocumentData(from: newValue, into: .back)
            }
        }
        .onChange(of: hologramItem) { _, newValue in
            Task {
                await loadDocumentData(from: newValue, into: .hologram)
            }
        }
        .onChange(of: selfieItem) { _, newValue in
            Task {
                await loadDocumentData(from: newValue, into: .selfie)
            }
        }
    }

    private var statusCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Aktueller Status")
                    .font(.subheadline.weight(.semibold))

                Spacer(minLength: 12)

                if canAbortVerificationFlow {
                    Button("Abbrechen") {
                        abortVerificationFlow()
                    }
                    .font(.footnote.weight(.bold))
                    .foregroundStyle(Color.red)
                }
            }

            HStack(spacing: 10) {
                Image(systemName: currentStatus == .verified ? "checkmark.seal.fill" : "clock.badge.exclamationmark.fill")
                    .foregroundStyle(currentStatus == .verified ? Color.green : Color.orange)

                Text(currentStatus.title)
                    .font(.headline.weight(.bold))
            }

            if profile.accountStatus == .disabled {
                Text("Bitte schliesse deine Verifizierung innerhalb von 24 Stunden ab, um eine Loeschung deines Accounts zu verhindern.")
                    .font(.footnote)
                    .foregroundStyle(.red)
            }

            if canAbortVerificationFlow {
                Text("Abbrechen loescht alle bisher aufgenommenen Bilder und setzt die Verifizierung in dieser Ansicht komplett zurueck.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 4)
    }

    private var canAbortVerificationFlow: Bool {
        guard currentStatus != .verified else {
            return false
        }

        return currentStatus == .pending || frontData != nil || backData != nil || hologramData != nil || selfieData != nil || !feedbackText.isEmpty || !precheckDetails.isEmpty
    }

    private var allDocumentsPresent: Bool {
        frontData != nil && backData != nil && hologramData != nil && selfieData != nil
    }

    private func documentPickerCard(title: String, subtitle: String, data: Data?, item: Binding<PhotosPickerItem?>, slot: VerificationPrecheckService.DocumentSlot) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                Text(subtitle)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            HStack(spacing: 10) {
                Button {
                    activeInputSlot = slot
                    presentPrimaryCapture(for: slot)
                } label: {
                    verificationActionButton(
                        title: primaryActionTitle(for: slot),
                        systemImage: primaryActionIcon(for: slot),
                        tint: Color(red: 0.90, green: 0.22, blue: 0.38)
                    )
                }
                .buttonStyle(.plain)

                PhotosPicker(selection: item, matching: .images) {
                    verificationActionButton(
                        title: "Mediathek",
                        systemImage: "photo.on.rectangle.angled",
                        tint: Color(red: 0.24, green: 0.49, blue: 0.93)
                    )
                }
                .buttonStyle(.plain)
            }

            Group {
                if let data, let image = UIImage(data: data) {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                        .frame(maxWidth: .infinity)
                        .frame(height: slot == .selfie ? 240 : 180)
                        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                } else {
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .fill(Color(.secondarySystemBackground))
                        .frame(height: slot == .selfie ? 240 : 180)
                        .overlay {
                            VStack(spacing: 8) {
                                Image(systemName: slot == .selfie ? "person.crop.square" : "doc.text.viewfinder")
                                    .font(.system(size: 26, weight: .semibold))
                                    .foregroundStyle(.secondary)
                                Text("Noch kein Bild ausgewaehlt")
                                    .font(.footnote)
                                    .foregroundStyle(.secondary)
                            }
                        }
                }
            }

            if let feedback = slotFeedback[slot] {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 8) {
                        Image(systemName: feedback.isValid ? "checkmark.seal.fill" : "exclamationmark.triangle.fill")
                            .foregroundStyle(feedback.isValid ? Color.green : Color.orange)
                        Text(feedback.title)
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(.primary)
                    }

                    ForEach(feedback.details, id: \.self) { detail in
                        Text(detail)
                            .font(.caption)
                            .foregroundStyle(feedback.isValid ? Color.secondary : Color.orange)
                    }
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background((feedback.isValid ? Color.green : Color.orange).opacity(0.08), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
        }
        .padding(.vertical, 4)
    }

    private func verificationActionButton(title: String, systemImage: String, tint: Color) -> some View {
        HStack(spacing: 8) {
            Image(systemName: systemImage)
                .font(.system(size: 15, weight: .semibold))
            Text(title)
                .font(.footnote.weight(.semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.85)
        }
        .foregroundStyle(tint)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .background(tint.opacity(0.10), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(tint.opacity(0.18), lineWidth: 1)
        )
    }

    private func primaryActionTitle(for slot: VerificationPrecheckService.DocumentSlot) -> String {
        switch slot {
        case .selfie:
            return "Selfie aufnehmen"
        case .back:
            return "Rueckseite fotografieren"
        case .hologram:
            return "Hologramm fotografieren"
        case .front:
            return "Dokument scannen"
        }
    }

    private func primaryActionIcon(for slot: VerificationPrecheckService.DocumentSlot) -> String {
        switch slot {
        case .selfie, .hologram, .back:
            return "camera"
        case .front:
            return "viewfinder"
        }
    }

    private var preferredCameraPosition: AVCaptureDevice.Position {
        activeInputSlot == .selfie ? .front : .back
    }

    private var cameraScreenTitle: String {
        switch activeInputSlot {
        case .selfie:
            return "Selfie aufnehmen"
        case .back:
            return "Rueckseite fotografieren"
        case .hologram:
            return "Hologramm fotografieren"
        case .front:
            return "Dokument fotografieren"
        case .none:
            return "Foto aufnehmen"
        }
    }

    private func loadStoredDocuments() {
        let bundle = storage.loadDocuments(profileID: profile.id)
        frontData = bundle.frontData
        backData = bundle.backData
        hologramData = bundle.hologramData
        selfieData = bundle.selfieData
    }

    private func evaluateStoredDocuments() {
        if let frontData {
            slotFeedback[.front] = precheckService.analyzeCapture(profile: profile, slot: .front, data: frontData)
        }
        if let backData {
            slotFeedback[.back] = precheckService.analyzeCapture(profile: profile, slot: .back, data: backData)
        }
        if let hologramData {
            slotFeedback[.hologram] = precheckService.analyzeCapture(profile: profile, slot: .hologram, data: hologramData)
        }
        if let selfieData {
            slotFeedback[.selfie] = precheckService.analyzeCapture(profile: profile, slot: .selfie, data: selfieData)
        }
    }

    private func loadDocumentData(from item: PhotosPickerItem?, into slot: VerificationPrecheckService.DocumentSlot) async {
        guard let item, let data = try? await item.loadTransferable(type: Data.self) else {
            return
        }

        await handleIncomingData(data, for: slot)
    }

    @MainActor
    private func handleIncomingData(_ data: Data, for slot: VerificationPrecheckService.DocumentSlot?) async {
        guard let slot else {
            return
        }

        switch slot {
        case .front:
            frontData = data
        case .back:
            backData = data
        case .hologram:
            hologramData = data
        case .selfie:
            selfieData = data
        }

        slotFeedback[slot] = precheckService.analyzeCapture(profile: profile, slot: slot, data: data)
    }

    private func presentPrimaryCapture(for slot: VerificationPrecheckService.DocumentSlot) {
        switch slot {
        case .front:
            presentDocumentScannerIfAvailable()
        case .selfie, .hologram, .back:
            presentCameraIfAvailable()
        }
    }

    private func presentDocumentScannerIfAvailable() {
        guard VNDocumentCameraViewController.isSupported else {
            feedbackText = "Der Dokument-Scanner ist auf diesem Geraet nicht verfuegbar. Bitte waehle notfalls ein Bild aus der Mediathek."
            isErrorFeedback = true
            return
        }

        showingDocumentScanner = true
    }

    private func presentCameraIfAvailable() {
        let desiredPosition = preferredCameraPosition
        guard AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: desiredPosition) != nil else {
            feedbackText = "Auf diesem Geraet ist keine Kamera verfuegbar. Bitte waehle ein Bild aus der Mediathek oder teste die Kamera auf einem echten iPhone."
            isErrorFeedback = true
            return
        }

        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            showingCamera = true
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { granted in
                DispatchQueue.main.async {
                    if granted {
                        showingCamera = true
                    } else {
                        feedbackText = "Ohne Kamerazugriff kann kein Foto aufgenommen werden. Bitte erlaube der App den Kamerazugriff in iOS Einstellungen > Datenschutz > Kamera."
                        isErrorFeedback = true
                    }
                }
            }
        case .denied, .restricted:
            feedbackText = "Der Kamerazugriff ist deaktiviert. Bitte erlaube der App den Kamerazugriff in iOS Einstellungen > Datenschutz > Kamera."
            isErrorFeedback = true
        @unknown default:
            feedbackText = "Die Kamera konnte gerade nicht gestartet werden. Bitte versuche es direkt noch einmal."
            isErrorFeedback = true
        }
    }

    private func submitVerification() async {
        guard let frontData, let backData, let hologramData, let selfieData else {
            feedbackText = "Bitte lade zuerst alle vier Bilder hoch."
            isErrorFeedback = true
            precheckDetails = []
            didPrecheckPass = false
            return
        }

        let precheckResult = precheckService.analyze(profile: profile, frontData: frontData, backData: backData, hologramData: hologramData, selfieData: selfieData)
        precheckDetails = precheckResult.details
        didPrecheckPass = precheckResult.isValid

        guard precheckResult.isValid else {
            feedbackText = "\(precheckResult.summary) Deine Aufnahmen bleiben erhalten. Du kannst jetzt gezielt einzelne Bilder neu aufnehmen oder direkt erneut absenden."
            isErrorFeedback = true
            return
        }

        isSubmitting = true
        defer { isSubmitting = false }

        if let errorMessage = await onSubmit(frontData, backData, hologramData, selfieData, precheckResult) {
            feedbackText = "\(errorMessage) Deine Aufnahmen bleiben erhalten. Du kannst jetzt gezielt einzelne Bilder neu aufnehmen oder direkt erneut absenden."
            isErrorFeedback = true
            return
        }

        currentStatus = .verified
        feedbackText = "Automatische Vorpruefung bestanden. Deine Unterlagen wurden gespeichert und dein Profil wurde direkt verifiziert."
        isErrorFeedback = false
    }

    private func markVerifiedForTesting() async {
        isSubmitting = true
        defer { isSubmitting = false }

        if let errorMessage = await onMarkVerifiedForTesting() {
            feedbackText = errorMessage
            isErrorFeedback = true
            return
        }

        currentStatus = .verified
        feedbackText = "Testkonto wurde ohne Dokumentenpruefung als verifiziert markiert."
        isErrorFeedback = false
    }

    private func resetVerificationCaptureState(with message: String) {
        showingCamera = false
        showingDocumentScanner = false
        activeInputSlot = nil

        storage.deleteDocuments(profileID: profile.id)

        frontItem = nil
        backItem = nil
        hologramItem = nil
        selfieItem = nil

        frontData = nil
        backData = nil
        hologramData = nil
        selfieData = nil

        slotFeedback = [:]
        precheckDetails = []
        didPrecheckPass = false
        currentStatus = .unverified
        feedbackText = message
        isErrorFeedback = true
    }

    private func abortVerificationFlow() {
        storage.deleteDocuments(profileID: profile.id)

        showingCamera = false
        showingDocumentScanner = false
        activeInputSlot = nil

        frontItem = nil
        backItem = nil
        hologramItem = nil
        selfieItem = nil

        frontData = nil
        backData = nil
        hologramData = nil
        selfieData = nil

        slotFeedback = [:]
        precheckDetails = []
        didPrecheckPass = false
        currentStatus = .unverified
        feedbackText = "Verifizierung wurde abgebrochen. Alle Bilder wurden geloescht und die Ansicht wurde komplett zurueckgesetzt."
        isErrorFeedback = false
    }
}

#Preview {
    NavigationStack {
        VerificationCenterView(profile: UserProfile(id: UUID(), name: "Vorschau", age: 30, city: "Hamburg", gender: .male, seekingGender: .female, searchingFor: "Freundschaft", bio: "Vorschauprofil", interests: [], hobbies: [], personalityTraits: [], occupation: "", photoSystemName: "person.crop.square.fill", verificationStatus: .unverified, distanceKm: 0), onSubmit: { _, _, _, _, _ in nil }, onMarkVerifiedForTesting: { nil })
    }
}