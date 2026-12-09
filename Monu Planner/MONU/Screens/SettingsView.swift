import SwiftUI
import Amplify

struct SettingsView: View {
    @Environment(\.monuTheme) private var theme
    @ObservedObject var store: MONUStore
    @ObservedObject var authManager: AuthenticationManager

    @State private var showDeleteConfirm = false
    @State private var isDeleting = false
    @State private var deleteError: String?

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
                        tone: Color(hex: 0x5C7C8C),
                        title: "Apple Calendar",
                        subtitle: store.appleLinked ? "Showing today's events" : "Not connected",
                        trailing: {
                            MONUToggle(isOn: store.appleLinked, tone: Color(hex: 0x5C7C8C)) {
                                store.toggleApple()
                            }
                        }
                    )
                    separator
                    settingsRow(
                        icon: .calLink,
                        tone: Color(hex: 0xC25B4A),
                        title: "Google Calendar",
                        subtitle: store.googleLinked ? "Showing today's events" : "Sign in with Google to connect",
                        trailing: {
                            MONUToggle(isOn: store.googleLinked, tone: Color(hex: 0xC25B4A)) {
                                store.toggleGoogle()
                            }
                        }
                    )
                    separator
                    settingsRow(
                        icon: .clock,
                        tone: Color(hex: 0x71875F),
                        title: "Timed tasks → calendar",
                        subtitle: store.pushTasksToCalendar
                            ? "New timed tasks appear in Apple Calendar"
                            : "Tasks stay only in MONU",
                        trailing: {
                            MONUToggle(isOn: store.pushTasksToCalendar, tone: Color(hex: 0x71875F)) {
                                store.togglePushTasks()
                            }
                        }
                    )
                }

                settingsGroup(title: "Appearance") {
                    settingsRow(
                        icon: store.isDark ? .moon : .sun,
                        title: "Dark mode",
                        subtitle: store.isDark ? "Easy on the eyes" : "Bright & warm",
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
                        tone: Color(hex: 0xB07A3C),
                        title: "Pomodoro timer",
                        subtitle: "\(store.focusTotal / 60) min focus sessions",
                        trailing: {
                            MONUToggle(isOn: store.pomoOn, tone: Color(hex: 0xB07A3C)) {
                                store.togglePomo()
                            }
                        }
                    )
                    separator
                    settingsRow(
                        icon: .bell,
                        tone: Color(hex: 0x8A6480),
                        title: "Daily reminders",
                        subtitle: "Nudge me at 8:00 AM",
                        trailing: {
                            MONUToggle(isOn: store.remindOn, tone: Color(hex: 0x8A6480)) {
                                store.toggleRemind()
                            }
                        }
                    )

                    settingsRow(
                        icon: .repeatIcon,
                        tone: Color(hex: 0x5C7C8C),
                        title: "Rhythm reminders",
                        subtitle: "Sunday review, monthly goals",
                        trailing: {
                            MONUToggle(isOn: store.rhythmRemindersOn, tone: Color(hex: 0x5C7C8C)) {
                                store.toggleRhythmReminders()
                            }
                        }
                    )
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
        .alert(
            "Account not deleted",
            isPresented: Binding(get: { deleteError != nil }, set: { if !$0 { deleteError = nil } })
        ) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(deleteError ?? "")
        }
    }

    private func deleteAccount() async {
        isDeleting = true
        defer { isDeleting = false }
        do {
            try await MONUAccountDeleter.deleteAllUserData()
            try await Amplify.Auth.deleteUser()
            UserDefaults.standard.removeObject(forKey: "monu_name")
            UserDefaults.standard.removeObject(forKey: "user_email")
            authManager.isAuthenticated = false
            authManager.currentUser = nil
        } catch {
            print("❌ Account deletion failed: \(error)")
            deleteError = "We couldn't finish deleting your account. Check your connection and try again — nothing was signed out."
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
                    Text(store.streak > 0 ? "\(store.streak)-day streak — keep it alive" : "Today is a good day to start")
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
        let chipColor = tone ?? theme.accentColor

        return HStack(spacing: 13) {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(chipColor.opacity(theme.isDark ? 0.18 : 0.12))
                .frame(width: 34, height: 34)
                .overlay {
                    MONUIcon(icon, size: 19)
                        .foregroundStyle(chipColor)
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
            Text("Version 2.0 · Plan your life, one moment at a time")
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
