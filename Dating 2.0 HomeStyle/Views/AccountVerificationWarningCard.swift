import SwiftUI

struct AccountVerificationWarningCard: View {
    let message: String
    var actionTitle: String? = nil

    @State private var isAttentionActive = false

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            ZStack {
                Circle()
                    .fill(Color.red.opacity(0.14))
                    .frame(width: 42, height: 42)

                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(Color.red)
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("Verifizierung abschliessen")
                    .font(.headline.weight(.bold))
                    .foregroundStyle(Color(red: 0.48, green: 0.06, blue: 0.10))

                Text(message)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color(red: 0.42, green: 0.12, blue: 0.08))
                    .fixedSize(horizontal: false, vertical: true)

                if let actionTitle {
                    HStack(spacing: 6) {
                        Text(actionTitle)
                            .font(.footnote.weight(.bold))
                        Image(systemName: "arrow.right.circle.fill")
                            .font(.footnote.weight(.bold))
                    }
                    .foregroundStyle(Color.red)
                    .padding(.top, 4)
                }
            }

            Spacer(minLength: 0)
        }
        .padding(18)
        .background(
            LinearGradient(
                colors: [Color(red: 1.0, green: 0.90, blue: 0.90), Color(red: 1.0, green: 0.96, blue: 0.84)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            ),
            in: RoundedRectangle(cornerRadius: 24, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(Color.red.opacity(0.35), lineWidth: 2)
        )
        .shadow(color: Color.red.opacity(isAttentionActive ? 0.34 : 0.12), radius: isAttentionActive ? 18 : 8, x: 0, y: 0)
        .scaleEffect(isAttentionActive ? 1.01 : 0.985)
        .opacity(isAttentionActive ? 1 : 0.72)
        .animation(.easeInOut(duration: 0.9).repeatForever(autoreverses: true), value: isAttentionActive)
        .onAppear {
            isAttentionActive = true
        }
    }
}

#Preview {
    AccountVerificationWarningCard(message: "Bitte schliesse deine Verifizierung innerhalb von 24 Stunden ab, um eine Loeschung deines Accounts zu verhindern.")
        .padding()
}