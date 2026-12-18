//
//  LoginView.swift
//  AeroEye
//
//  Editorial "daylight" sign-in: oversized ink headline, underlined
//  instrument fields and a single cobalt action block.
//

import SwiftUI
import UIKit

struct LoginView: View {
    @ObservedObject var session: AppSession

    @State private var identifier = ""
    @State private var passcode = ""
    @State private var isPasswordVisible = false
    @FocusState private var focusedField: Field?

    private enum Field: Hashable {
        case identifier
        case password
    }

    private var isSubmitting: Bool { session.isSigningIn }

    private var canSubmit: Bool {
        !identifier.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !passcode.isEmpty && !isSubmitting
    }

    var body: some View {
        ZStack {
            AeroTheme.canvas.ignoresSafeArea()
            DotGrid(spacing: 26, color: AeroTheme.ink.opacity(0.05)).ignoresSafeArea()

            GeometryReader { proxy in
                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 0) {
                        brandBar
                        Spacer(minLength: 32)
                        headline
                        Spacer(minLength: 30)
                        form
                        Spacer(minLength: 28)
                        footer
                    }
                    .padding(.horizontal, 24)
                    .padding(.top, 12)
                    .padding(.bottom, 16)
                    .frame(minHeight: proxy.size.height, alignment: .top)
                }
            }
        }
    }

    // MARK: - Brand bar

    private var brandBar: some View {
        HStack(spacing: 9) {
            DroneGlyph(color: AeroTheme.ink, lineWidth: 1.2, size: 16)
            Text("AEROEYE")
                .font(.system(size: 10, weight: .bold, design: .monospaced))
                .tracking(2.4)
                .foregroundColor(AeroTheme.ink)
            Spacer()
            AeroLabel("Ops console", size: 8, color: AeroTheme.inkMuted)
        }
    }

    // MARK: - Headline

    private var headline: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 7) {
                Rectangle()
                    .fill(AeroTheme.accent)
                    .frame(width: 20, height: 3)
                AeroLabel("Industrial aerial inspection", size: 8, color: AeroTheme.accentDeep)
            }

            Text("See the fleet,\nnot the noise.")
                .font(.system(size: 40, weight: .heavy))
                .tracking(-1.8)
                .lineSpacing(1)
                .foregroundColor(AeroTheme.ink)
                .lineLimit(2)
                .minimumScaleFactor(0.8)
                .fixedSize(horizontal: false, vertical: true)

            Text("Live 360° drone video, machine telemetry and AR tag detection — in one console.")
                .font(AeroType.text(13))
                .foregroundColor(AeroTheme.inkSoft)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)

            TickStrip(count: 52, height: 12,
                      tint: AeroTheme.ruleStrong,
                      accentEvery: 7,
                      accent: AeroTheme.accent)
                .padding(.top, 2)
        }
    }

    // MARK: - Form

    private var form: some View {
        VStack(alignment: .leading, spacing: 20) {
            identifierField
            passwordField
            if let error = session.loginError {
                errorBanner(error)
                    .transition(.opacity)
            }
            signInButton
            demoNote
        }
        .animation(.easeInOut(duration: 0.2), value: session.loginError)
    }

    private func errorBanner(_ message: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Rectangle()
                .fill(AeroTheme.signal)
                .frame(width: 2, height: 30)

            VStack(alignment: .leading, spacing: 3) {
                AeroLabel("Sign in failed", size: 8, color: AeroTheme.signal)
                Text(message)
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundColor(AeroTheme.signal)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var identifierField: some View {
        VStack(alignment: .leading, spacing: 8) {
            AeroLabel("Identifier", size: 8, color: AeroTheme.inkMuted)

            HStack(spacing: 10) {
                Image(systemName: "person")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(focusedField == .identifier ? AeroTheme.ink : AeroTheme.inkMuted)

                TextField("operator@plant4", text: $identifier)
                    .font(AeroType.text(15))
                    .foregroundColor(AeroTheme.ink)
                    .accentColor(AeroTheme.ink)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled(true)
                    .textContentType(.username)
                    .keyboardType(.emailAddress)
                    .focused($focusedField, equals: .identifier)
                    .submitLabel(.next)
                    .onSubmit { focusedField = .password }
                    .accessibilityLabel("Identifier")
            }
            .frame(height: 36)
            .overlay(alignment: .bottom) {
                Rectangle()
                    .fill(focusedField == .identifier ? AeroTheme.ink : AeroTheme.ruleStrong)
                    .frame(height: focusedField == .identifier ? 1.5 : 1)
            }
        }
    }

    private var passwordField: some View {
        VStack(alignment: .leading, spacing: 8) {
            AeroLabel("Passcode", size: 8, color: AeroTheme.inkMuted)

            HStack(spacing: 10) {
                Image(systemName: "lock")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(focusedField == .password ? AeroTheme.ink : AeroTheme.inkMuted)

                Group {
                    if isPasswordVisible {
                        TextField("••••••••", text: $passcode)
                            .accessibilityLabel("Passcode")
                    } else {
                        SecureField("••••••••", text: $passcode)
                            .accessibilityLabel("Passcode")
                    }
                }
                .font(AeroType.text(15))
                .foregroundColor(AeroTheme.ink)
                .accentColor(AeroTheme.ink)
                .textContentType(.password)
                .focused($focusedField, equals: .password)
                .submitLabel(.go)
                .onSubmit { signIn() }

                Button { isPasswordVisible.toggle() } label: {
                    Image(systemName: isPasswordVisible ? "eye.slash" : "eye")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(AeroTheme.inkMuted)
                        .frame(width: 24, height: 24)
                        .contentShape(Rectangle())
                }
                .buttonStyle(PlainButtonStyle())
                .accessibilityLabel(isPasswordVisible ? "Hide passcode" : "Show passcode")
            }
            .frame(height: 36)
            .overlay(alignment: .bottom) {
                Rectangle()
                    .fill(focusedField == .password ? AeroTheme.ink : AeroTheme.ruleStrong)
                    .frame(height: focusedField == .password ? 1.5 : 1)
            }
        }
    }

    private var signInButton: some View {
        Button(action: signIn) {
            HStack(spacing: 12) {
                Text("Enter console")
                    .font(AeroType.label(11))
                    .tracking(1.8)

                Spacer()

                if isSubmitting {
                    ProgressView()
                        .progressViewStyle(CircularProgressViewStyle(tint: AeroTheme.accentBright))
                        .scaleEffect(0.8)
                        .frame(width: 30, height: 30)
                } else {
                    Image(systemName: "arrow.up.right")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(canSubmit ? AeroTheme.canvas : AeroTheme.inkMuted)
                        .frame(width: 30, height: 30)
                        .background(
                            RoundedRectangle(cornerRadius: 4, style: .continuous)
                                .fill(canSubmit ? AeroTheme.accent : AeroTheme.canvasSunken)
                        )
                }
            }
            .foregroundColor(canSubmit ? AeroTheme.canvas : AeroTheme.inkMuted)
            .padding(.leading, 18)
            .padding(.trailing, 8)
            .frame(maxWidth: .infinity)
            .frame(height: 52)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(canSubmit ? AeroTheme.ink : AeroTheme.canvasSunken)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .stroke(canSubmit ? AeroTheme.ink : AeroTheme.ruleStrong, lineWidth: 1)
            )
        }
        .buttonStyle(PressableButtonStyle())
        .disabled(!canSubmit || isSubmitting)
        .padding(.top, 2)
    }

    private var demoNote: some View {
        HStack(spacing: 8) {
            Rectangle()
                .fill(AeroTheme.accent)
                .frame(width: 3, height: 10)
            Text("Signed in to api.redylab.dpdns.org")
                .font(.system(size: 10.5, weight: .medium))
                .foregroundColor(AeroTheme.inkMuted)
        }
    }

    // MARK: - Footer

    private var footer: some View {
        VStack(spacing: 10) {
            Hairline()
            HStack {
                AeroLabel("Aeroeye systems", size: 8, color: AeroTheme.inkMuted)
                Spacer()
                AeroLabel("v1.0 / api", size: 8, color: AeroTheme.inkMuted)
            }
        }
    }

    // MARK: - Actions

    private func signIn() {
        guard canSubmit else { return }
        focusedField = nil
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        let email = identifier
        let password = passcode
        Task { await session.signIn(email: email, password: password) }
    }
}

struct LoginView_Previews: PreviewProvider {
    static var previews: some View { LoginView(session: AppSession()) }
}
