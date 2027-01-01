import Supabase
import SwiftUI

/// Sign in, sign up and forgot password (src/pages/Login.tsx). Signing in moves the app on by itself: see Session.
struct LoginView: View {
    enum Mode { case signIn, signUp }
    private enum Field { case email, password }
    /// Shown instead of the form once an e-mail is sent.
    private struct Notice {
        let title, body: LocalizedStringResource
    }

    @State var mode: Mode
    @State private var email = ""
    @State private var password = ""
    @State private var busy = false
    @State private var error: String?
    @State private var notice: Notice?
    @FocusState private var focus: Field?

    private var signUp: Bool { mode == .signUp }
    private var address: String { email.trimmingCharacters(in: .whitespaces) }

    var body: some View {
        Group {
            if let notice { sent(notice) } else { form }
        }
        .barTitle(String(localized: signUp ? .loginSwitchToSignup : .loginSignIn))
        .animation(.arrive, value: notice == nil)
        .trackScreen("login")
    }

    /// The e-mail is on its way.
    private func sent(_ notice: Notice) -> some View {
        CourtPage {
            PageHeader(title: String(localized: notice.title)) {
                Text(notice.body).multilineTextAlignment(.center)
            }
        } content: {
            Section {
                Button(.loginBackToLogin) {
                    self.notice = nil
                    mode = .signIn
                }
                .buttonStyle(.secondary)
                .onCourtRow()
            }
        }
    }

    private var form: some View {
        CourtPage {
            PageHeader(title: String(localized: signUp ? .loginSwitchToSignup : .loginSignIn))
        } content: {
            Section {
                FormField(.loginEmail) {
                    TextField(.loginEmail, text: $email, prompt: Text(.loginEmailPlaceholder).foregroundStyle(.hint))
                        .textContentType(.username)
                        .keyboardType(.emailAddress)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .focused($focus, equals: .email)
                        .submitLabel(.next)
                        .onSubmit { focus = .password }
                }
                FormField(.loginPassword) {
                    SecureField(.loginPassword, text: $password, prompt: Text(signUp ? .loginPasswordHint : .loginPassword).foregroundStyle(.hint))
                        .textContentType(signUp ? .newPassword : .password)
                        .focused($focus, equals: .password)
                        .submitLabel(.go)
                        .onSubmit(submit)
                }
            }
            if let error {
                Section { Text(error).foregroundStyle(.danger) }
            }
            Section {
                VStack(spacing: Space.item) {
                    let ready = !address.isEmpty && !password.isEmpty
                    // It lights up once there is something to send.
                    PrimaryButton(title: signUp ? .loginCreateAccount : .loginSignIn, busy: busy, style: ready ? .primary : .secondary, action: submit)
                        .disabled(!ready)
                        .animation(.arrive, value: ready)
                    if !signUp { TextButton(title: .loginForgot, action: forgot).disabled(busy) }
                    TextButton(title: signUp ? .loginSignIn : .loginSwitchToSignup) {
                        withAnimation(.arrive) { mode = signUp ? .signIn : .signUp }
                        error = nil
                    }
                }
                .onCourtRow()
            }
            if signUp { Section { Text(.loginPrivacyBody).courtNote() } }
        }
        .sensoryFeedback(.error, trigger: error) { $1 != nil }
        .scrollDismissesKeyboard(.interactively)
    }

    private func submit() {
        guard !address.isEmpty, !password.isEmpty else { return }
        if signUp, password.count < 8 {
            error = String(localized: .loginPasswordTooShort)
            return
        }
        send {
            if signUp {
                let response = try await supabase.auth.signUp(
                    email: address, password: password,
                    redirectTo: Backend.website.appending(path: "tournois")
                )
                if response.session == nil {
                    notice = Notice(title: .loginAlmostDoneTitle, body: .loginAlmostDoneBody)
                }
            } else {
                try await supabase.auth.signIn(email: address, password: password)
            }
        }
    }

    private func forgot() {
        guard !address.isEmpty else {
            error = String(localized: .loginForgotNeedsEmail)
            return
        }
        send {
            try await supabase.auth.resetPasswordForEmail(
                address, redirectTo: Backend.website.appending(path: "nouveau-mot-de-passe")
            )
            notice = Notice(title: .loginResetSentTitle, body: .loginResetSentBody(email: address))
        }
    }

    private func send(_ request: @escaping () async throws -> Void) {
        error = nil
        focus = nil
        busy = true
        Task {
            do { try await request() } catch { self.error = authMessage(error) }
            busy = false
        }
    }
}

/// A second way out of a form, in plain words under its button.
private struct TextButton: View {
    let title: LocalizedStringResource
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title).font(.body.weight(.semibold)).frame(maxWidth: .infinity, minHeight: 44).contentShape(.rect)
        }
        .buttonStyle(.pressable)
    }
}
