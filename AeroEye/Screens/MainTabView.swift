//
//  MainTabView.swift
//  AeroEye
//
//  Content switcher with a dark floating dock that hovers over the
//  dashboard. The selected section is marked by a cobalt block that slides
//  between tabs.
//

import SwiftUI
import UIKit

enum AeroTab: String, CaseIterable, Identifiable {
    case dashboard
    case drone
    case ar

    var id: String { rawValue }

    var title: String {
        switch self {
        case .dashboard: return "Fleet"
        case .drone:     return "Drone"
        case .ar:        return "AR Scan"
        }
    }

    var index: String {
        switch self {
        case .dashboard: return "01"
        case .drone:     return "02"
        case .ar:        return "03"
        }
    }

    var icon: String {
        switch self {
        case .dashboard: return "square.grid.2x2"
        case .drone:     return "dot.radiowaves.left.and.right"
        case .ar:        return "viewfinder"
        }
    }
}

struct MainTabView: View {
    @ObservedObject var session: AppSession
    var onSignOut: () -> Void

    @State private var selection: AeroTab = .dashboard
    @Namespace private var tabHighlight

    var body: some View {
        ZStack(alignment: .bottom) {
            AeroTheme.canvas.ignoresSafeArea()

            mainContent

            if selection == .dashboard {
                tabBar
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.spring(response: 0.34, dampingFraction: 0.85), value: selection)
    }

    private var mainContent: some View {
        GeometryReader { proxy in
            ZStack {
                DashboardView(session: session, onSignOut: onSignOut)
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

    // MARK: - Dock

    private var tabBar: some View {
        HStack(spacing: 4) {
            ForEach(AeroTab.allCases) { tab in
                tabButton(tab)
            }
        }
        .padding(5)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(AeroTheme.ink)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(Color.white.opacity(0.10), lineWidth: 1)
        )
        .aeroLift(0.18)
        .padding(.horizontal, 14)
        .padding(.top, 6)
        .padding(.bottom, 8)
    }

    private func tabButton(_ tab: AeroTab) -> some View {
        let selected = isSelected(tab)

        return Button { select(tab) } label: {
            HStack(spacing: 6) {
                Text(tab.index)
                    .font(.system(size: 8, weight: .bold, design: .monospaced))
                    .opacity(selected ? 0.6 : 0.5)

                Image(systemName: tab.icon)
                    .font(.system(size: 13, weight: .semibold))

                Text(tab.title.uppercased())
                    .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                    .tracking(1.1)
            }
            .foregroundColor(selected ? AeroTheme.canvas : AeroTheme.canvas.opacity(0.6))
            .frame(maxWidth: .infinity)
            .frame(height: 44)
            .background(
                ZStack {
                    if selected {
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(AeroTheme.accent)
                            .matchedGeometryEffect(id: "tabHighlight", in: tabHighlight)
                            .shadow(color: AeroTheme.accent.opacity(0.28), radius: 9, x: 0, y: 4)
                    }
                }
            )
            .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        }
        .buttonStyle(PlainButtonStyle())
        .accessibilityLabel(tab.title)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func isSelected(_ tab: AeroTab) -> Bool { selection == tab }

    private func select(_ tab: AeroTab) {
        guard tab != selection else { return }
        UISelectionFeedbackGenerator().selectionChanged()
        withAnimation(.spring(response: 0.32, dampingFraction: 0.82)) {
            selection = tab
        }
    }

    private func closeAR() {
        withAnimation(.easeInOut(duration: 0.22)) { selection = .dashboard }
    }

    private func closeDrone() {
        withAnimation(.easeInOut(duration: 0.22)) { selection = .dashboard }
    }
}

struct MainTabView_Previews: PreviewProvider {
    static var previews: some View {
        MainTabView(session: AppSession.preview(), onSignOut: {})
    }
}
