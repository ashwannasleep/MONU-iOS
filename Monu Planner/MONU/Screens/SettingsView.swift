import SwiftUI
import Amplify
import StoreKit

struct SettingsView: View {
    @Environment(\.monuTheme) private var theme
    @ObservedObject var store: MONUStore
    @ObservedObject var authManager: AuthenticationManager

    @State private var showDeleteConfirm = false
    @State private var isDeleting = false
    @State private var deleteError: String?
    @State private var showMailFallback = false
    @Environment(\.openURL) private var openURL
    @Environment(\.requestReview) private var requestReview

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 0) {
                header
                    .padding(.bottom, 20)

                profileCard
                    .padding(.bottom, 22)

                settingsGroup(title: "Connected calendars") {
                    settingsRow(
                        icon: .calLink,
                        title: "Apple Calendar",
                        subtitle: store.appleLinked ? "Showing today's events" : "Not connected",
                        trailing: {
                            MONUToggle(isOn: store.appleLinked) {
                                store.toggleApple()
                            }
                        }
                    )
                    separator
                    settingsRow(
                        icon: .calLink,
                        title: "Google Calendar",
                        subtitle: store.googleLinked ? "Showing today's events" : "Sign in with Google to connect",
                        trailing: {
                            MONUToggle(isOn: store.googleLinked) {
                                store.toggleGoogle()
                            }
                        }
                    )
                    separator
                    settingsRow(
                        icon: .clock,
                        title: "Timed tasks → calendar",
                        subtitle: store.pushTasksToCalendar
                            ? "New timed tasks appear in Apple Calendar"
                            : "Tasks stay only in MONU",
                        trailing: {
                            MONUToggle(isOn: store.pushTasksToCalendar) {
                                store.togglePushTasks()
                            }
                        }
                    )
                }

                settingsGroup(title: "Appearance") {
                    settingsRow(
                        icon: store.isDark ? .moon : .sun,
                        title: "Dark mode",
                        subtitle: store.isDark ? "On" : "Off",
                        trailing: {
                            MONUToggle(isOn: store.isDark) {
                                store.toggleDark()
                            }
                        }
                    )
                    separator
                    accentPicker
                }

                settingsGroup(title: "Focus & reminders") {
                    settingsRow(
                        icon: .timer,
                        title: "Pomodoro timer",
                        subtitle: "\(store.focusTotal / 60) min focus sessions",
                        trailing: {
                            MONUToggle(isOn: store.pomoOn) {
                                store.togglePomo()
                            }
                        }
                    )
                    separator
                    settingsRow(
                        icon: .bell,
                        title: "Daily reminders",
                        subtitle: "Every day at 8:00 AM",
                        trailing: {
                            MONUToggle(isOn: store.remindOn) {
                                store.toggleRemind()
                            }
                        }
                    )

                    settingsRow(
                        icon: .repeatIcon,
                        title: "Rhythm reminders",
                        subtitle: "Sunday review, monthly goals",
                        trailing: {
                            MONUToggle(isOn: store.rhythmRemindersOn) {
                                store.toggleRhythmReminders()
                            }
                        }
                    )
                }

                settingsGroup(title: "Feedback") {
                    settingsRow(
                        icon: .note,
                        title: "Send feedback",
                        subtitle: MONULinks.feedbackEmail,
                        trailing: {
                            MONUIcon(.chevR, size: 17)
                                .foregroundStyle(theme.inkTertiary)
                        }
                    )
                    .contentShape(Rectangle())
                    .onTapGesture(perform: sendFeedback)
                    separator
                    settingsRow(
                        icon: .heart,
                        title: "Leave a review",
                        subtitle: "On the App Store",
                        trailing: {
                            MONUIcon(.chevR, size: 17)
                                .foregroundStyle(theme.inkTertiary)
                        }
                    )
                    .contentShape(Rectangle())
                    .onTapGesture(perform: leaveReview)
                }

                settingsGroup(title: "Account") {
                    settingsRow(
                        icon: .doorOut,
                        title: "Sign out",
                        subtitle: store.email.isEmpty ? nil : store.email,
                        trailing: {
                            MONUIcon(.chevR, size: 17)
                                .foregroundStyle(theme.inkTertiary)
                        }
                    )
                    .contentShape(Rectangle())
                    .onTapGesture {
                        Task { await authManager.signOut() }
                    }
                    separator
                    settingsRow(
                        icon: .trash,
                        tone: Color(hex: 0xC25B4A),
                        title: isDeleting ? "Deleting account…" : "Delete account",
                        subtitle: "Erases your data for good",
                        trailing: {
                            if isDeleting {
                                ProgressView()
                            } else {
                                MONUIcon(.chevR, size: 17)
                                    .foregroundStyle(theme.inkTertiary)
                            }
                        }
                    )
                    .contentShape(Rectangle())
                    .onTapGesture {
                        guard !isDeleting else { return }
                        showDeleteConfirm = true
                    }
                }

                footer
                    .padding(.top, 8)
            }
            .monuTopInset()
            .padding(.horizontal, 18)
            .padding(.bottom, MONULayout.bottomScrollInset)
        }
        .confirmationDialog(
            "Delete your account?",
            isPresented: $showDeleteConfirm,
            titleVisibility: .visible
        ) {
            Button("Delete everything", role: .destructive) {
                Task { await deleteAccount() }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This permanently removes your account and all tasks, habits, dreams, and bucket list items.")
        }
        .alert("No mail app set up", isPresented: $showMailFallback) {
            Button("Copy address") {
                UIPasteboard.general.string = MONULinks.feedbackEmail
            }
            Button("OK", role: .cancel) {}
        } message: {
            Text("Write to \(MONULinks.feedbackEmail)")
        }
        .alert(
            "Account not deleted",
            isPresented: Binding(get: { deleteError != nil }, set: { if !$0 { deleteError = nil } })
        ) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(deleteError ?? "")
        }
    }

    /// Opens a new email to MONU with the app and iOS version filled in,
    /// so a bug report says what it ran on.
    private func sendFeedback() {
        var mail = URLComponents()
        mail.scheme = "mailto"
        mail.path = MONULinks.feedbackEmail
        mail.queryItems = [
            URLQueryItem(name: "subject", value: "MONU feedback"),
            URLQueryItem(name: "body", value: "\n\n\n—\nMONU \(MONULinks.version) · iOS \(UIDevice.current.systemVersion)"),
        ]
        guard let url = mail.url else { showMailFallback = true; return }
        openURL(url) { accepted in
            if !accepted { showMailFallback = true }
        }
    }

    /// The App Store's write-a-review page once the app ID is set; until
    /// then, Apple's in-app rating prompt (which iOS may choose not to show).
    private func leaveReview() {
        if !MONULinks.appStoreID.isEmpty,
           let url = URL(string: "https://apps.apple.com/app/id\(MONULinks.appStoreID)?action=write-review") {
            openURL(url)
        } else {
            requestReview()
        }
    }

    private func deleteAccount() async {
        isDeleting = true
        defer { isDeleting = false }
        do {
            try await MONUAccountDeleter.deleteAllUserData()
            try await Amplify.Auth.deleteUser()
            MONUStore.clearLocalAccountData()
            authManager.isAuthenticated = false
            authManager.currentUser = nil
        } catch {
            print("❌ Account deletion failed: \(error)")
            deleteError = "We couldn't finish deleting your account. Check your connection and try again. You are still signed in."
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 2) {
            MONUEyebrow(text: "moment & you", accentTint: true)
            Text("Settings")
                .font(theme.serif(30, weight: .medium))
                .foregroundStyle(theme.ink)
                .kerning(-0.3)
        }
        .padding(.top, 4)
    }

    private var profileCard: some View {
        MONUCard(padding: 16) {
            HStack(spacing: 14) {
                Circle()
                    .fill(theme.accentColor)
                    .frame(width: 52, height: 52)
                    .overlay {
                        Text(String((store.name.isEmpty ? "You" : store.name).prefix(1)))
                            .font(theme.serif(24, weight: .semibold))
                            .foregroundStyle(theme.accentInk)
                    }

                VStack(alignment: .leading, spacing: 2) {
                    Text(store.name.isEmpty ? "You" : store.name)
                        .font(theme.serif(20, weight: .semibold))
                        .foregroundStyle(theme.ink)
                    Text(store.streak > 0 ? "\(store.streak)-day streak" : "No streak yet")
                        .font(theme.sans(13))
                        .foregroundStyle(theme.inkSecondary)
                }

                Spacer()
            }
        }
    }

    private func settingsGroup<Content: View>(title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            MONUEyebrow(text: title)
                .padding(.horizontal, 6)
            MONUCard(padding: 0) {
                content()
            }
        }
        .padding(.bottom, 22)
    }

    private func settingsRow<Trailing: View>(
        icon: MONUIconName,
        tone: Color? = nil,
        title: String,
        subtitle: String? = nil,
        @ViewBuilder trailing: () -> Trailing
    ) -> some View {
        return HStack(spacing: 13) {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(tone.map { $0.opacity(theme.isDark ? 0.18 : 0.12) } ?? theme.surfaceSecondary)
                .frame(width: 34, height: 34)
                .overlay {
                    MONUIcon(icon, size: 19)
                        .foregroundStyle(tone ?? theme.inkSecondary)
                }

            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(theme.sans(15.5, weight: .semibold))
                    .foregroundStyle(theme.ink)
                if let subtitle {
                    Text(subtitle)
                        .font(theme.sans(12.5))
                        .foregroundStyle(theme.inkSecondary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            trailing()
        }
        .padding(.horizontal, 15)
        .padding(.vertical, 13)
    }

    private var separator: some View {
        Rectangle()
            .fill(theme.line)
            .frame(height: 1)
            .padding(.leading, 62)
    }

    private var accentPicker: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Accent color")
                .font(theme.sans(15.5, weight: .semibold))
                .foregroundStyle(theme.ink)

            HStack(spacing: 11) {
                ForEach(MONUAccentName.allCases) { accent in
                    let isSelected = store.accentName == accent
                    Button {
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                            store.setAccent(accent)
                        }
                    } label: {
                        ZStack {
                            Circle()
                                .fill(accent.hex)
                                .frame(width: 34, height: 34)

                            if isSelected {
                                Circle()
                                    .stroke(theme.ink, lineWidth: 2.5)
                                    .frame(width: 34, height: 34)

                                Circle()
                                    .stroke(theme.background, lineWidth: 2)
                                    .frame(width: 40, height: 40)
                            }
                        }
                        .shadow(color: .black.opacity(0.15), radius: 2, x: 0, y: 1)
                    }
                    .buttonStyle(.monuPress)
                }
            }
            .sensoryFeedback(.selection, trigger: store.accentName)
        }
        .padding(.horizontal, 15)
        .padding(.vertical, 14)
    }

    private var footer: some View {
        VStack(spacing: 2) {
            Text("MONU")
                .font(theme.serif(22, weight: .semibold))
                .kerning(4)
                .foregroundStyle(theme.inkTertiary)
            Text("Version \(MONULinks.version)")
                .font(theme.sans(11.5))
                .foregroundStyle(theme.inkTertiary)
        }
        .frame(maxWidth: .infinity)
    }
}

private struct MONUToggle: View {
    @Environment(\.monuTheme) private var theme
    let isOn: Bool
    var tone: Color?
    let onToggle: () -> Void

    var body: some View {
        let color = tone ?? theme.accentColor

        Button(action: onToggle) {
            Capsule()
                .fill(isOn ? color : (theme.isDark ? Color.white.opacity(0.16) : Color.black.opacity(0.14)))
                .frame(width: 50, height: 30)
                .overlay(alignment: isOn ? .trailing : .leading) {
                    Circle()
                        .fill(.white)
                        .shadow(color: .black.opacity(0.3), radius: 1.5, x: 0, y: 1)
                        .padding(3)
                }
                .animation(.spring(response: 0.3, dampingFraction: 0.7), value: isOn)
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.impact(flexibility: .soft, intensity: 0.6), trigger: isOn)
    }
}

#Preview("Settings") {
    struct PreviewWrapper: View {
        @StateObject private var store = MONUStore()
        @StateObject private var auth = AuthenticationManager()
        var body: some View {
            SettingsView(store: store, authManager: auth)
                .background(store.theme.background)
                .environment(\.monuTheme, store.theme)
        }
    }
    return PreviewWrapper()
}

enum MONULinks {
    static let feedbackEmail = "contactmonuplanner@gmail.com"
    /// The app's Apple ID: App Store Connect → App Information → Apple ID
    /// (digits only). Empty until set; "Leave a review" then falls back to
    /// the in-app rating prompt.
    static let appStoreID = ""

    /// "2.0 (1)"
    static var version: String {
        let info = Bundle.main.infoDictionary
        let short = info?["CFBundleShortVersionString"] as? String ?? "?"
        let build = info?["CFBundleVersion"] as? String ?? "?"
        return "\(short) (\(build))"
    }
}
