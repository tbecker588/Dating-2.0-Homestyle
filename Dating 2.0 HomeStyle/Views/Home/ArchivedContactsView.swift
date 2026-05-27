import SwiftUI

struct ArchivedContactsView: View {
    @EnvironmentObject private var unlockManager: UnlockContactManager
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                if unlockManager.activeArchivedContacts.isEmpty {
                    ContentUnavailableView(
                        "Noch keine Kontakte im Archiv",
                        systemImage: "archivebox",
                        description: Text("Sobald eine Kontaktfreigabe beidseitig bestaetigt wurde, erscheint der Kontakt hier automatisch mit den freigegebenen Kontaktdaten.")
                    )
                    .listRowBackground(Color.clear)
                } else {
                    ForEach(unlockManager.activeArchivedContacts) { entry in
                        ArchivedContactRow(entry: entry)

                        Button("In Papierkorb verschieben") {
                            unlockManager.moveArchivedContactToTrash(contactID: entry.id)
                        }
                        .foregroundStyle(.orange)

                        Button("Dauerhaft loeschen", role: .destructive) {
                            unlockManager.permanentlyDeleteArchivedContact(contactID: entry.id)
                        }
                    }
                }
            }
            .navigationTitle("Archiv")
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

struct TrashContactsView: View {
    @EnvironmentObject private var unlockManager: UnlockContactManager
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Text("Kontakte im Papierkorb werden nach 30 Tagen automatisch endgueltig geloescht.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                if unlockManager.trashedArchivedContacts.isEmpty {
                    ContentUnavailableView(
                        "Papierkorb ist leer",
                        systemImage: "trash",
                        description: Text("Hier liegen archivierte Kontakte, die du spaeter wiederherstellen oder sofort endgueltig loeschen kannst.")
                    )
                    .listRowBackground(Color.clear)
                } else {
                    ForEach(unlockManager.trashedArchivedContacts) { entry in
                        ArchivedContactRow(entry: entry)

                        if let trashedAt = entry.trashedAt {
                            Text("Im Papierkorb seit \(trashedAt.formatted(date: .abbreviated, time: .omitted))")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }

                        Button("Wiederherstellen") {
                            unlockManager.restoreArchivedContact(contactID: entry.id)
                        }

                        Button("Jetzt endgueltig loeschen", role: .destructive) {
                            unlockManager.permanentlyDeleteArchivedContact(contactID: entry.id)
                        }
                    }
                }
            }
            .navigationTitle("Papierkorb")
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

private struct ArchivedContactRow: View {
    let entry: ArchivedContactEntry

    var body: some View {
        HStack(spacing: 12) {
            ArchivedContactThumbnail(entry: entry)

            VStack(alignment: .leading, spacing: 4) {
                Text(entry.profile.name)
                    .font(.headline)
                if !entry.profile.city.isEmpty {
                    Text(entry.profile.city)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                if let email = entry.contactInfo.email {
                    Text("E-Mail: \(email)")
                        .font(.subheadline)
                }
                if let phoneNumber = entry.contactInfo.phoneNumber {
                    Text("Telefon: \(phoneNumber)")
                        .font(.subheadline)
                }
                Text("Archiviert am \(entry.archivedAt.formatted(date: .abbreviated, time: .omitted))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 4)
    }
}

private struct ArchivedContactThumbnail: View {
    let entry: ArchivedContactEntry

    var body: some View {
        Group {
            if let remoteImageURL = URL(string: entry.profile.remoteImageURL), !entry.profile.remoteImageURL.isEmpty {
                AsyncImage(url: remoteImageURL) { phase in
                    if let image = phase.image {
                        image
                            .resizable()
                            .scaledToFill()
                    } else {
                        fallbackAvatar
                    }
                }
            } else {
                fallbackAvatar
            }
        }
        .frame(width: 44, height: 44)
        .clipShape(RoundedRectangle(cornerRadius: 10))
    }

    private var fallbackAvatar: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 10)
                .fill(Color.teal)

            Image(systemName: entry.profile.photoSystemName)
                .resizable()
                .scaledToFit()
                .padding(6)
                .foregroundStyle(.white)
        }
    }
}