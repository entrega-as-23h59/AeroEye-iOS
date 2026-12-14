//
//  MainTabView.swift
//  AeroEye
//

import SwiftUI
import UIKit

enum AeroTab: String, CaseIterable, Identifiable {
    case dashboard = "Fleet"
    case drone     = "Drone"
    case ar        = "AR Scan"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .dashboard: return "square.grid.2x2.fill"
        case .drone:     return "dot.radiowaves.left.and.right"
        case .ar:        return "camera.viewfinder"
        }
    }
}

struct MainTabView: View {
    var onSignOut: () -> Void

    @State private var selection: AeroTab = .dashboard

    var body: some View {
        ZStack {
            Color(hex: 0x060A14).ignoresSafeArea()

            VStack(spacing: 0) {
                mainContent
                if selection != .ar && selection != .drone {
                    Spacer(minLength: 8)
                    navBar.padding(.bottom, 4)
                }
            }
        }
        .animation(.spring(response: 0.35, dampingFraction: 0.8), value: selection)
    }

    private var mainContent: some View {
        GeometryReader { proxy in
            ZStack {
                DashboardView(onSignOut: onSignOut)
                    .opacity(selection == .dashboard ? 1 : 0)
                    .allowsHitTesting(selection == .dashboard)
                    .accessibilityHidden(selection != .dashboard)

                DroneView(isActive: selection == .drone, onClose: closeDrone)
                    .opacity(selection == .drone ? 1 : 0)
                    .allowsHitTesting(selection == .drone)
                    .accessibilityHidden(selection != .drone)

                if selection == .ar {
                    ARModeView(onClose: closeAR)
                        .transition(.opacity)
                        .zIndex(1)
                }
            }
            .frame(width: proxy.size.width)
        }
    }

    // MARK: - Floating capsule nav bar (iOS 15 compatible)

    private var navBar: some View {
        HStack(spacing: 0) {
            ForEach(AeroTab.allCases) { tab in
                navItem(for: tab)
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(
            Capsule()
                .fill(Color.white.opacity(0.08))
                .overlay(Capsule().stroke(Color.white.opacity(0.12), lineWidth: 0.5))
        )
        .padding(.horizontal, 16)
        .shadow(color: Color.black.opacity(0.3), radius: 16, x: 0, y: 4)
    }

    private func navItem(for tab: AeroTab) -> some View {
        Button(action: { select(tab) }) {
            HStack(spacing: 8) {
                Image(systemName: tab.icon)
                    .font(.system(size: 18, weight: isSelected(tab) ? .semibold : .regular))
                    .frame(width: 20)
                Text(tab.rawValue)
                    .font(.system(size: 12, weight: isSelected(tab) ? .semibold : .medium))
            }
            .foregroundColor(isSelected(tab) ? Color(hex: 0x38BDF8) : Color(hex: 0x64748B))
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
            .background(isSelected(tab)
                ? Capsule()
                    .fill(Color(hex: 0x38BDF8).opacity(0.12))
                : nil)
        }
        .buttonStyle(PlainButtonStyle())
        .accessibilityLabel(tab.rawValue)
        .accessibilityAddTraits(isSelected(tab) ? .isSelected : [])
    }

    private func isSelected(_ tab: AeroTab) -> Bool { selection == tab }

    private func select(_ tab: AeroTab) {
        guard tab != selection else { return }
        UISelectionFeedbackGenerator().selectionChanged()
        withAnimation(.easeOut(duration: 0.18)) { selection = tab }
    }

    private func closeAR() {
        withAnimation(.easeInOut(duration: 0.22)) { selection = .dashboard }
    }

    private func closeDrone() {
        withAnimation(.easeInOut(duration: 0.22)) { selection = .dashboard }
    }
}

struct MainTabView_Previews: PreviewProvider {
    static var previews: some View { MainTabView(onSignOut: {}) }
}
