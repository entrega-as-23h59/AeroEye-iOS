//
//  RootView.swift
//  AeroEye
//

import SwiftUI

struct RootView: View {
    @StateObject private var session = AppSession()

    var body: some View {
        ZStack {
            AeroTheme.canvas.ignoresSafeArea()

            if session.isAuthenticated {
                MainTabView(session: session, onSignOut: signOut)
                    .transition(.opacity)
            } else {
                LoginView(session: session)
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.3), value: session.isAuthenticated)
        .preferredColorScheme(.light)
        .tint(AeroTheme.ink)
    }

    private func signOut() {
        withAnimation(.easeInOut(duration: 0.25)) {
            session.signOut()
        }
    }
}

struct RootView_Previews: PreviewProvider {
    static var previews: some View {
        RootView()
    }
}
