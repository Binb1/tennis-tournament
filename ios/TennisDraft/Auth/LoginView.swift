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
    @Environment(\.theme) private var theme

    private var signUp: Bool { mode == .signUp }
    private var address: String { email.trimmingCharacters(in: .whitespaces) }

    var body: some View {
        CourtPage {
            PageTitle(
                eyebrow: signUp ? .loginSignupEyebrow : .loginSigninEyebrow,
                title: String(localized: signUp ? .loginSignupTitle : .loginSigninTitle)
            )
            if let notice {
                noticeCard(notice)
            } else {
                form
            }
            privacy
        }
        .navigationBarTitleDisplayMode(.inline)
        .trackScreen("login")
    }

    @ViewBuilder private var form: some View {
        CourtField(label: .loginEmail) {
            TextField(.loginEmail, text: $email, prompt: Text(.loginEmailPlaceholder).foregroundStyle(theme.chalk.opacity(0.5)))
                .textContentType(.username)
                .keyboardType(.emailAddress)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .focused($focus, equals: .email)
                .submitLabel(.next)
                .onSubmit { focus = .password }
        }
        VStack(alignment: .leading, spacing: 4) {
            PasswordField(label: .loginPassword, hint: signUp ? .loginPasswordHint : nil, password: $password)
                .textContentType(signUp ? .newPassword : .password)
                .focused($focus, equals: .password)
                .submitLabel(.go)
                .onSubmit(submit)
            if !signUp {
                Button(.loginForgot, action: forgot)
                    .font(.subheadline)
                    .underline()
                    .frame(minHeight: 44)
                    .disabled(busy)
            }
        }
        if let error { ErrorBanner(message: error) }
        PrimaryButton(title: signUp ? .loginCreateAccount : .loginSignIn, busy: busy, action: submit)
            .disabled(address.isEmpty || password.isEmpty)
        HStack {
            Text(signUp ? .loginHaveAccount : .loginNoAccount)
            Button(signUp ? .loginSignIn : .loginSwitchToSignup) {
                mode = signUp ? .signIn : .signUp
                error = nil
            }
            .bold()
            .underline()
        }
        .font(.subheadline)
        .frame(maxWidth: .infinity, minHeight: 44)
    }

    private func noticeCard(_ notice: Notice) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(notice.title).font(theme.display(24, relativeTo: .title))
            Text(notice.body)
            Button(.loginBackToLogin) {
                self.notice = nil
                mode = .signIn
            }
            .font(.subheadline)
            .underline()
            .frame(minHeight: 44)
        }
        .card()
    }

    private var privacy: some View {
        VStack(alignment: .leading, spacing: 8) {
            ChalkLine().opacity(0.6)
            Text(.loginPrivacyTitle).microLabel().padding(.top, 12)
            Text(.loginPrivacyBody).font(.footnote).opacity(0.9)
        }
        .padding(.top, 12)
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
