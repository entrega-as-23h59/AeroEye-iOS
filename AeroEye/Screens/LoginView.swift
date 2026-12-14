//
//  LoginView.swift
//  AeroEye
//

import SwiftUI
import UIKit

struct LoginView: View {
    var onSignIn: () -> Void

    @State private var identifier = ""
    @State private var password = ""
    @State private var isPasswordVisible = false
    @State private var isSubmitting = false
    @FocusState private var focusedField: Field?

    private enum Field: Hashable {
        case identifier
        case password
    }

    private var canSubmit: Bool {
        !identifier.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !password.isEmpty
    }

    var body: some View {
        ZStack {
            backgroundLayer
            content
        }
    }

    // MARK: - Background

    private var backgroundLayer: some View {
        ZStack {
            Color(hex: 0x060A14).ignoresSafeArea()

            RadialGradient(
                colors: [Color(hex: 0x38BDF8).opacity(0.12), Color.clear],
                center: .topLeading,
                startRadius: 0, endRadius: 400
            )
            .offset(x: -60, y: -120)

            RadialGradient(
                colors: [Color(hex: 0x818CF8).opacity(0.08), Color.clear],
                center: .bottomTrailing,
                startRadius: 0, endRadius: 350
            )
            .offset(x: 80, y: 60)
        }
    }

    // MARK: - Content

    private var content: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 0) {
                Spacer(minLength: 0)

                // Logo
                logoSection

                // Brand text
                VStack(spacing: 6) {
                    Text("AEROEYE")
                        .font(.system(size: 22, weight: .bold, design: .rounded))
                        .foregroundColor(Color(hex: 0xF1F5F9))
                        .tracking(4)
                    Text("Machine monitoring, from the air.")
                        .font(.system(size: 13, weight: .regular))
                        .foregroundColor(Color.hex(0x64748B))
                        .multilineTextAlignment(.center)
                }
                .padding(.bottom, 36)

                // Form
                VStack(spacing: 14) {
                    emailField
                    passwordFieldWithToggle
                    signInButton
                    demoNote
                }
                .padding(.horizontal, 28)

                Spacer(minLength: 0)
                footerBrand
                Spacer(minLength: 20)
            }
        }
    }

    private var logoSection: some View {
        ZStack {
            Circle().stroke(Color(hex: 0x38BDF8).opacity(0.2), lineWidth: 1.5).frame(width: 66, height: 66)
            Circle().fill(AeroTheme.primaryGradient).frame(width: 58, height: 58)
            Image(systemName: "camera.aperture")
                .font(.system(size: 26, weight: .medium)).foregroundColor(.white)
        }
        .padding(.bottom, 16)
    }

    private var emailField: some View {
        HStack(spacing: 12) {
            Image(systemName: "envelope")
                .font(.system(size: 14, weight: .medium))
                .foregroundColor(focusedField == .identifier ? Color(hex: 0x38BDF8) : Color(hex: 0x64748B))
            TextField("Email or username", text: $identifier)
                .font(.system(size: 15, weight: .medium))
                .foregroundColor(Color(hex: 0xF1F5F9))
                .accentColor(Color(hex: 0x38BDF8))
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled(true)
                .textContentType(.username)
                .keyboardType(.emailAddress)
                .focused($focusedField, equals: .identifier)
                .submitLabel(.next)
                .onSubmit { focusedField = .password }
        }
        .padding(.horizontal, 16)
        .frame(height: 50)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color.white.opacity(0.06))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(
                    focusedField == .identifier
                        ? Color(hex: 0x38BDF8).opacity(0.5)
                        : Color.white.opacity(0.1),
                    lineWidth: focusedField == .identifier ? 1.25 : 0.75
                )
        )
    }

    private var passwordFieldWithToggle: some View {
        HStack(spacing: 12) {
            Image(systemName: "lock")
                .font(.system(size: 14, weight: .medium))
                .foregroundColor(focusedField == .password ? Color(hex: 0x38BDF8) : Color(hex: 0x64748B))
            Group {
                if isPasswordVisible { TextField("Password", text: $password) }
                else { SecureField("Password", text: $password) }
            }
            .font(.system(size: 15, weight: .medium))
            .foregroundColor(Color(hex: 0xF1F5F9))
            .accentColor(Color(hex: 0x38BDF8))
            .textContentType(.password)
            .focused($focusedField, equals: .password)
            .submitLabel(.go)
            .onSubmit { signIn() }

            Button { isPasswordVisible.toggle() } label: {
                Image(systemName: isPasswordVisible ? "eye.slash" : "eye")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundColor(Color(hex: 0x64748B))
                    .frame(width: 28, height: 28).contentShape(Rectangle())
            }
            .buttonStyle(PlainButtonStyle())
        }
        .padding(.horizontal, 16)
        .frame(height: 50)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color.white.opacity(0.06))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(
                    focusedField == .password
                        ? Color(hex: 0x38BDF8).opacity(0.5)
                        : Color.white.opacity(0.1),
                    lineWidth: focusedField == .password ? 1.25 : 0.75
                )
        )
    }

    private var signInButton: some View {
        Button(action: signIn) {
            HStack(spacing: 10) {
                if isSubmitting {
                    ProgressView().progressViewStyle(CircularProgressViewStyle(tint: .white)).scaleEffect(0.85)
                } else {
                    Text("Sign In").font(.system(size: 16, weight: .semibold))
                    Image(systemName: "arrow.right").font(.system(size: 13, weight: .semibold))
                }
            }
            .foregroundColor(.white)
            .frame(maxWidth: .infinity).frame(height: 50)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(canSubmit ? AeroTheme.primaryGradient : Color(hex: 0x1E293B))
            )
            .opacity(canSubmit ? 1 : 0.4)
        }
        .buttonStyle(PressableButtonStyle())
        .disabled(!canSubmit || isSubmitting)
        .padding(.top, 4)
    }

    private var demoNote: some View {
        HStack(spacing: 6) {
            Image(systemName: "info.circle.fill")
                .font(.system(size: 10, weight: .medium)).foregroundColor(Color(hex: 0x64748B))
            Text("Demo build — any credentials will work.")
                .font(.system(size: 11.5)).foregroundColor(Color(hex: 0x475569))
        }.padding(.top, 4)
    }

    private var footerBrand: some View {
        Text("AEROEYE · INDUSTRIAL SYSTEMS")
            .font(.system(size: 10, weight: .medium)).tracking(1.5)
            .foregroundColor(Color(hex: 0x475569)).padding(.bottom, 8)
    }

    private func signIn() {
        guard canSubmit, !isSubmitting else { return }
        focusedField = nil
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        withAnimation(.easeInOut(duration: 0.15)) { isSubmitting = true }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.65) {
            isSubmitting = false
            onSignIn()
        }
    }
}

struct LoginView_Previews: PreviewProvider {
    static var previews: some View { LoginView(onSignIn: {}) }
}
