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
            if let notice {
                ContentUnavailableView {
                    Text(notice.title)
                } description: {
                    Text(notice.body).foregroundStyle(.white)
                } actions: {
                    Button(.loginBackToLogin) {
                        self.notice = nil
                        mode = .signIn
                    }
                    .buttonStyle(.glass)
                }
                .foregroundStyle(.white)
                .onCourt()
            } else {
                form
            }
        }
        .navigationTitle(signUp ? .loginSwitchToSignup : .loginSignIn)
        .navigationBarTitleDisplayMode(.large)
        .trackScreen("login")
    }

    private var form: some View {
        CourtList {
            Section {
                TextField(.loginEmail, text: $email, prompt: Text(.loginEmailPlaceholder).foregroundStyle(.quiet))
                    .textContentType(.username)
                    .keyboardType(.emailAddress)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .focused($focus, equals: .email)
                    .submitLabel(.next)
                    .onSubmit { focus = .password }
                SecureField(.loginPassword, text: $password, prompt: Text(.loginPassword).foregroundStyle(.quiet))
                    .textContentType(signUp ? .newPassword : .password)
                    .focused($focus, equals: .password)
                    .submitLabel(.go)
                    .onSubmit(submit)
                if signUp { Text(.loginPasswordHint).font(.footnote).foregroundStyle(.quiet) }
            }
            if let error {
                Section { Text(error).foregroundStyle(.danger) }
            }
            Section {
                PrimaryButton(title: signUp ? .loginCreateAccount : .loginSignIn, busy: busy, action: submit)
                    .disabled(address.isEmpty || password.isEmpty)
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
            }
            Section {
                if !signUp { Button(.loginForgot, action: forgot).disabled(busy) }
                Button(signUp ? .loginSignIn : .loginSwitchToSignup) {
                    mode = signUp ? .signIn : .signUp
                    error = nil
                }
            }
            if signUp { Section { Text(.loginPrivacyBody).font(.footnote).foregroundStyle(.quiet) } }
        }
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
