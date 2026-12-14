//
//  DashboardView.swift
//  AeroEye
//

import SwiftUI

struct DashboardView: View {
    var onSignOut: () -> Void

    @State private var query = ""
    @State private var showSignOut = false
    @State private var expandedMachineId: String?

    private var filteredMachines: [Machine] {
        let search = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !search.isEmpty else { return SampleData.machines }
        return SampleData.machines.filter { m in
            m.name.lowercased().contains(search) ||
            m.id.lowercased().contains(search) ||
            m.status.label.lowercased().contains(search)
        }
    }

    var body: some View {
        GeometryReader { proxy in
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 24) {
                    header
                    searchBar
                    statsRow
                    machinesSection
                        .padding(.top, 4)
                }
                .padding(.horizontal, 20)
                .padding(.top, 12)
                .padding(.bottom, 32)
                .frame(width: proxy.size.width)
            }
        }
        .alert("Sign out?", isPresented: $showSignOut) {
            Button("Sign Out", role: .destructive) { onSignOut() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("You can sign back in with any credentials.")
        }
    }

    // MARK: - Header

    private var header: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text("FLEET MONITOR")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundColor(Color(hex: 0x475569))
                    .tracking(1.5)
                Text("Overview")
                    .font(.system(size: 24, weight: .bold, design: .rounded))
                    .foregroundColor(Color(hex: 0xF1F5F9))
                    .lineLimit(1).minimumScaleFactor(0.85)
                Text(SampleData.sectorName + " · Live")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(Color(hex: 0x64748B))
            }
            Spacer()
            signOutButton
        }.padding(.bottom, 4)
    }

    private var signOutButton: some View {
        Button { showSignOut = true } label: {
            ZStack {
                Circle().fill(Color.white.opacity(0.08)).frame(width: 40, height: 40)
                Image(systemName: "rectangle.portrait.and.arrow.right")
                    .font(.system(size: 16, weight: .medium)).foregroundColor(Color(hex: 0x64748B))
            }
            .overlay(Circle().stroke(Color.white.opacity(0.1), lineWidth: 0.75))
        }
        .buttonStyle(PressableButtonStyle())
    }

    // MARK: - Search bar

    private var searchBar: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 14, weight: .medium)).foregroundColor(Color(hex: 0x475569))
            TextField("Search machines…", text: $query)
                .font(.system(size: 14, weight: .regular))
                .foregroundColor(Color(hex: 0xF1F5F9))
                .accentColor(Color(hex: 0x38BDF8))
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled(true)
                .submitLabel(.search)
            if !query.isEmpty {
                Button { query = "" } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 14)).foregroundColor(Color(hex: 0x64748B))
                        .contentShape(Rectangle())
                }
                .buttonStyle(PlainButtonStyle())
            }
        }
        .padding(.horizontal, 14).frame(height: 42)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.white.opacity(0.06)))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous)
            .stroke(Color.white.opacity(0.1), lineWidth: 0.75))
    }

    // MARK: - Stats row (horizontal pills)

    private var statsRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                statPill(icon: "cpu", label: "Total", value: "\(SampleData.totalMachines)",
                         tint: Color(hex: 0x38BDF8))
                statPill(icon: "exclamationmark.triangle.fill", label: "Alerts",
                         value: "\(SampleData.activeAlerts)", tint: Color(hex: 0xFBBF24))
                statPill(icon: "checkmark.circle.fill", label: "Uptime",
                         value: SampleData.uptime, tint: Color(hex: 0x34D399))
            }
            .padding(.horizontal, 2).padding(.top, 4)
        }
    }

    private func statPill(icon: String, label: String, value: String, tint: Color) -> some View {
        VStack(spacing: 8) {
            HStack(spacing: 5) {
                Image(systemName: icon).font(.system(size: 12, weight: .medium)).foregroundColor(tint).frame(width: 14)
                Text(label).font(.system(size: 11, weight: .medium)).foregroundColor(Color(hex: 0x64748B)).lineLimit(1)
            }
            Text(value).font(.system(size: 20, weight: .bold, design: .rounded)).foregroundColor(Color(hex: 0xF1F5F9)).lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .frame(minHeight: 72)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color.hex(0x101528))
                .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(tint.opacity(0.15), lineWidth: 0.75))
        )
    }

    // MARK: - Machines section

    private var machinesSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Machines").font(.system(size: 17, weight: .semibold)).foregroundColor(Color(hex: 0xF1F5F9))
                Spacer()
                Text(machineCountText)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(Color(hex: 0x475569))
                    .padding(.horizontal, 10).padding(.vertical, 5)
                    .background(Capsule().fill(Color.white.opacity(0.06)))
            }
            if filteredMachines.isEmpty { emptyState }
            else {
                LazyVStack(spacing: 12) {
                    ForEach(filteredMachines) { machine in machineCard(machine: machine) }
                }
            }
        }
    }

    private var machineCountText: String {
        if query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return "\(SampleData.machines.count) of \(SampleData.totalMachines)"
        }
        let count = filteredMachines.count
        return "\(count) result\(count == 1 ? "" : "s")"
    }

    private var emptyState: some View {
        VStack(spacing: 12) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 32, weight: .light)).foregroundColor(Color(hex: 0x334155))
            Text("No machines found").font(.system(size: 16, weight: .semibold)).foregroundColor(Color(hex: 0x94A3B8))
            Text("Try a different name or ID.").font(.system(size: 13)).foregroundColor(Color(hex: 0x475569))
        }
        .frame(maxWidth: .infinity).padding(.vertical, 40)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color.white.opacity(0.04)))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(Color.white.opacity(0.08), lineWidth: 0.75))
    }

    // MARK: - Machine card

    @ViewBuilder
    private func machineCard(machine: Machine) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 12) {
                    ZStack {
                        Circle().fill(statusBgColor(for: machine.status))
                        Image(systemName: machine.symbol).font(.system(size: 17, weight: .medium))
                            .foregroundColor(statusTint(for: machine.status))
                    }.frame(width: 42, height: 42)

                    VStack(alignment: .leading, spacing: 3) {
                        Text(machine.name).font(.system(size: 16, weight: .semibold)).foregroundColor(Color(hex: 0xF1F5F9)).lineLimit(1)
                        Text(machine.id).font(.system(size: 11.5)).foregroundColor(Color(hex: 0x475569))
                    }
                    Spacer()
                    statusBadge(status: machine.status)
                }
                metricsRow(for: machine)
            }
            .padding(16)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color.hex(0x101528))
                    .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(statusBorder(for: machine.status), lineWidth: 0.75))
            )

            if expandedMachineId == machine.id && !machine.status.isNormal {
                expandedDetails(machine: machine)
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }

            if expandedMachineId != machine.id && !machine.status.isNormal {
                expandButton(for: machine)
                    .background(Color.white.opacity(0.03))
                    .clipShape(RoundedRectangle(cornerRadius: 0, style: .continuous))
                    .clipped()
            }
        }
    }

    // MARK: - Metrics row

    private func metricsRow(for machine: Machine) -> some View {
        HStack(spacing: 16) {
            if machine.status.isNormal, let operational = machine.operational {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Operational").font(.system(size: 10.5, weight: .medium)).foregroundColor(Color(hex: 0x475569))
                    Text(String(format: "%.1f%%", operational)).font(.system(size: 14, weight: .semibold)).foregroundColor(Color(hex: 0x34D399))
                }
            }
            if case .warning(let detail) = machine.status,
               let tempMetric = machine.metrics.first(where: { $0.label.contains("Temp") }) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Temperature").font(.system(size: 10.5, weight: .medium)).foregroundColor(Color(hex: 0x475569))
                    Text(tempMetric.value).font(.system(size: 14, weight: .semibold)).foregroundColor(Color(hex: 0xFBBF24))
                }
            }
            Spacer()
            Sparkline(data: machine.trend, tint: machine.status.isNormal ? Color(hex: 0x34D399) : Color(hex: 0xFBBF24))
                .frame(width: 60, height: 22)
        }
    }

    // MARK: - Status badge

    private func statusBadge(status: MachineStatus) -> some View {
        HStack(spacing: 5) {
            Circle().fill(statusTint(for: status)).frame(width: 5, height: 5)
            Text(status.label).font(.system(size: 10.5, weight: .semibold)).lineLimit(1).minimumScaleFactor(0.8)
        }
        .foregroundColor(statusTint(for: status))
        .padding(.horizontal, 9).padding(.vertical, 5)
        .background(Capsule().fill(statusTint(for: status).opacity(0.1)))
    }

    // MARK: - Expanded details

    private func expandedDetails(machine: Machine) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Rectangle().fill(Color.white.opacity(0.06)).frame(height: 0.5).padding(.horizontal, 16).padding(.vertical, 8)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 2), spacing: 8) {
                ForEach(machine.metrics) { metric in
                    VStack(alignment: .leading, spacing: 3) {
                        Text(metric.label).font(.system(size: 10.5, weight: .medium)).foregroundColor(Color(hex: 0x475569))
                        Text(metric.value).font(.system(size: 13, weight: .semibold)).foregroundColor(Color(hex: 0xF1F5F9)).lineLimit(1).minimumScaleFactor(0.85)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(10)
                    .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Color.white.opacity(0.04)))
                }
            }
            .padding(.horizontal, 16)
            recommendationBox(machine: machine).padding(.horizontal, 16).padding(.bottom, 16)
        }
    }

    private func recommendationBox(machine: Machine) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "lightbulb").font(.system(size: 12, weight: .medium)).foregroundColor(Color(hex: 0x38BDF8))
            Text(machine.recommendation).font(.system(size: 12)).foregroundColor(Color(hex: 0x94A3B8)).fixedSize(horizontal: false, vertical: true)
        }
        .padding(12).frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous)
            .fill(Color(hex: 0x38BDF8).opacity(0.06))
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(Color(hex: 0x38BDF8).opacity(0.12), lineWidth: 0.5)))
    }

    // MARK: - Expand button

    private func expandButton(for machine: Machine) -> some View {
        Button {
            withAnimation(.easeInOut(duration: 0.22)) {
                expandedMachineId = expandedMachineId == machine.id ? nil : machine.id
            }
        } label: {
            HStack(spacing: 4) {
                Text(expandedMachineId == machine.id ? "Hide Details" : "View Details")
                    .font(.system(size: 12, weight: .semibold)).foregroundColor(Color(hex: 0x38BDF8))
                Image(systemName: "chevron.down").font(.system(size: 8, weight: .bold))
                    .foregroundColor(Color(hex: 0x38BDF8))
                    .rotationEffect(.degrees(expandedMachineId == machine.id ? 180 : 0))
            }
            .padding(.horizontal, 12).padding(.vertical, 8)
        }
        .buttonStyle(PressableButtonStyle())
    }

    // MARK: - Helpers

    private func statusTint(for status: MachineStatus) -> Color {
        switch status {
        case .normal:     return Color(hex: 0x34D399)
        case .anomaly:    return Color(hex: 0xF87171)
        case .warning:    return Color(hex: 0xFBBF24)
        }
    }

    private func statusBgColor(for status: MachineStatus) -> Color {
        switch status {
        case .normal:     return Color(hex: 0x34D399).opacity(0.12)
        case .anomaly:    return Color(hex: 0xF87171).opacity(0.12)
        case .warning:    return Color(hex: 0xFBBF24).opacity(0.12)
        }
    }

    private func statusBorder(for status: MachineStatus) -> Color {
        switch status {
        case .normal:     return Color(hex: 0x34D399).opacity(0.12)
        case .anomaly:    return Color(hex: 0xF87171).opacity(0.12)
        case .warning:    return Color(hex: 0xFBBF24).opacity(0.12)
        }
    }
}

struct DashboardView_Previews: PreviewProvider {
    static var previews: some View { DashboardView(onSignOut: {}) }
}
