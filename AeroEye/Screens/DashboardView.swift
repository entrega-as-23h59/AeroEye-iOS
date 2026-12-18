//
//  DashboardView.swift
//  AeroEye
//
//  Fleet overview as an editorial ledger: oversized masthead, a factory
//  selector, a single instrument strip, and machine rows with health ribbons
//  and live telemetry served by the AeroEye API.
//

import SwiftUI

struct DashboardView: View {
    @ObservedObject var session: AppSession
    var onSignOut: () -> Void

    @State private var query = ""
    @State private var showSignOut = false
    @State private var expandedMachineId: String?
    @FocusState private var searchFocused: Bool

    private var machines: [Machine] { session.machines }

    private var filteredMachines: [Machine] {
        let search = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !search.isEmpty else { return machines }
        return machines.filter { machine in
            machine.name.lowercased().contains(search) ||
            machine.code.lowercased().contains(search) ||
            machine.status.label.lowercased().contains(search)
        }
    }

    var body: some View {
        ZStack {
            AeroTheme.canvas.ignoresSafeArea()
            DotGrid(spacing: 26, color: AeroTheme.ink.opacity(0.05)).ignoresSafeArea()

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 0) {
                    topBar.padding(.bottom, 28)
                    masthead.padding(.bottom, 22)
                    factorySelector.padding(.bottom, 16)
                    instrumentStrip.padding(.bottom, 16)
                    searchRow.padding(.bottom, 26)
                    machinesSection.padding(.bottom, 26)
                    footerMeta
                }
                .padding(.horizontal, 20)
                .padding(.top, 10)
                .padding(.bottom, 92)
            }
            .refreshable {
                await session.refreshMachines()
            }
        }
        .alert("Sign out?", isPresented: $showSignOut) {
            Button("Sign Out", role: .destructive) { onSignOut() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("You will need to sign in again to view the fleet.")
        }
    }

    // MARK: - Top bar

    private var topBar: some View {
        HStack(spacing: 9) {
            DroneGlyph(color: AeroTheme.ink, lineWidth: 1.2, size: 17)

            Text("AEROEYE")
                .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                .tracking(2.2)
                .foregroundColor(AeroTheme.ink)

            Spacer()

            AeroLabel(operatorLabel, size: 8, color: AeroTheme.inkMuted)

            Button { showSignOut = true } label: {
                Image(systemName: "rectangle.portrait.and.arrow.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(AeroTheme.ink)
                    .frame(width: 34, height: 34)
                    .background(
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(AeroTheme.surface)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .stroke(AeroTheme.rule, lineWidth: 1)
                    )
            }
            .buttonStyle(PressableButtonStyle())
            .accessibilityLabel("Sign out")
        }
    }

    // MARK: - Masthead

    private var masthead: some View {
        VStack(alignment: .leading, spacing: 12) {
            AeroLabel(factoryHeading, size: 9, color: AeroTheme.inkMuted)

            HStack(alignment: .top, spacing: 14) {
                Text("Fleet")
                    .font(AeroType.display(52))
                    .tracking(-2.2)
                    .foregroundColor(AeroTheme.ink)
                    .fixedSize()

                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 5) {
                        SignalDot(color: session.isLoadingMachines ? AeroTheme.amber : AeroTheme.accentDeep, size: 5)
                        AeroLabel(session.isLoadingMachines ? "Syncing" : "Live", size: 8.5, color: AeroTheme.ink)
                    }
                    AeroLabel("\(machines.count) reporting", size: 8, color: AeroTheme.inkMuted)
                }
                .padding(.top, 8)

                Spacer(minLength: 0)
            }

            HStack(spacing: 9) {
                AeroLabel("\(machines.count) units", size: 8.5, color: AeroTheme.inkSoft)
                metaDot
                AeroLabel("\(alertCount) alerts", size: 8.5,
                          color: alertCount > 0 ? AeroTheme.signal : AeroTheme.inkSoft)
                metaDot
                AeroLabel("\(uptimeText) uptime", size: 8.5, color: AeroTheme.inkSoft)
            }
        }
    }

    private var metaDot: some View {
        Rectangle()
            .fill(AeroTheme.ruleStrong)
            .frame(width: 2, height: 2)
            .rotationEffect(.degrees(45))
    }

    // MARK: - Factory selector

    private var factorySelector: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                AeroLabel("Factory", size: 8, color: AeroTheme.inkMuted)
                Spacer()
                if session.isLoadingFactories {
                    AeroLabel("Loading", size: 8, color: AeroTheme.inkMuted)
                }
            }

            if let error = session.factoriesError {
                errorPanel(title: "Could not load factories", message: error) {
                    Task { await session.loadFactories() }
                }
            } else {
                factoryMenu
            }
        }
    }

    private var factoryMenu: some View {
        Menu {
            ForEach(session.factories) { factory in
                Button {
                    Task { await session.selectFactory(factory) }
                } label: {
                    if factory.id == session.selectedFactory?.id {
                        Label(factory.name, systemImage: "checkmark")
                    } else {
                        Text(factory.name)
                    }
                }
            }
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "building.2")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(AeroTheme.ink)

                VStack(alignment: .leading, spacing: 3) {
                    Text(session.selectedFactory?.name ?? "Select a factory")
                        .font(AeroType.text(14))
                        .foregroundColor(session.selectedFactory == nil ? AeroTheme.inkMuted : AeroTheme.ink)
                        .lineLimit(1)

                    if let subtitle = session.selectedFactory?.subtitle {
                        AeroLabel(subtitle, size: 7.5, color: AeroTheme.inkMuted)
                    }
                }

                Spacer(minLength: 0)

                Image(systemName: "chevron.up.chevron.down")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundColor(AeroTheme.inkMuted)
            }
            .padding(.horizontal, 12)
            .frame(height: 50)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
            .aeroPanel(radius: 6, fill: AeroTheme.surfaceHigh)
        }
        .disabled(session.factories.isEmpty || session.isLoadingFactories)
        .opacity(session.factories.isEmpty ? 0.6 : 1)
        .accessibilityLabel("Factory")
        .accessibilityValue(session.selectedFactory?.name ?? "None")
    }

    // MARK: - Instrument strip

    private var instrumentStrip: some View {
        HStack(spacing: 0) {
            TickDial(progress: session.uptimeFraction,
                     value: "\(Int((session.uptimeFraction * 100).rounded()))",
                     caption: "Uptime", size: 116)
                .padding(.trailing, 16)
                .padding(.vertical, 2)

            Rectangle()
                .fill(AeroTheme.rule)
                .frame(width: 1)
                .padding(.vertical, 10)

            VStack(alignment: .leading, spacing: 12) {
                instrumentCell(label: "Units monitored",
                               value: String(format: "%02d", machines.count),
                               note: "\(machines.count) reporting",
                               tint: AeroTheme.ink)
                Hairline()
                instrumentCell(label: "Active alerts",
                               value: String(format: "%02d", alertCount),
                               note: alertNote,
                               tint: alertCount > 0 ? AeroTheme.signal : AeroTheme.inkSoft)
            }
            .padding(.leading, 16)

            Spacer(minLength: 0)
        }
        .padding(14)
        .aeroPanel(radius: 10, fill: AeroTheme.surfaceHigh)
    }

    private func instrumentCell(label: String, value: String, note: String, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            AeroLabel(label, size: 8, color: AeroTheme.inkMuted)
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(value)
                    .font(AeroType.number(24))
                    .foregroundColor(tint)
                Text(note)
                    .font(.system(size: 9.5, weight: .medium))
                    .foregroundColor(AeroTheme.inkMuted)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
        }
    }

    // MARK: - Search

    private var searchRow: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(searchFocused ? AeroTheme.ink : AeroTheme.inkMuted)

            TextField("Search machines", text: $query)
                .font(AeroType.text(14))
                .foregroundColor(AeroTheme.ink)
                .accentColor(AeroTheme.ink)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled(true)
                .submitLabel(.search)
                .focused($searchFocused)

            if !query.isEmpty {
                Button { query = "" } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 13))
                        .foregroundColor(AeroTheme.inkMuted)
                        .contentShape(Rectangle())
                }
                .buttonStyle(PlainButtonStyle())
                .accessibilityLabel("Clear search")
            }
        }
        .padding(.horizontal, 12)
        .frame(height: 44)
        .background(
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(AeroTheme.surfaceHigh)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .stroke(searchFocused ? AeroTheme.ink : AeroTheme.rule,
                        lineWidth: searchFocused ? 1.5 : 1)
        )
    }

    // MARK: - Machines

    private var machinesSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                AeroLabel("01", size: 9, color: AeroTheme.accentDeep)
                Text("Machines")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(AeroTheme.ink)

                if session.isLoadingMachines && !machines.isEmpty {
                    ProgressView()
                        .progressViewStyle(CircularProgressViewStyle(tint: AeroTheme.inkMuted))
                        .scaleEffect(0.55)
                        .frame(width: 14, height: 14)
                }

                Spacer()
                AeroLabel(machineCountText, size: 8, color: AeroTheme.inkMuted)
            }

            if let error = session.machinesError {
                errorPanel(title: "Could not load machines", message: error) {
                    Task { await session.refreshMachines() }
                }
            } else if session.isLoadingMachines && machines.isEmpty {
                loadingState
            } else if filteredMachines.isEmpty {
                if machines.isEmpty {
                    emptyFactoryState
                } else {
                    emptyState
                }
            } else {
                VStack(spacing: 0) {
                    ForEach(filteredMachines) { machine in
                        machineRow(machine)
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                .aeroPanel(radius: 10)
            }
        }
    }

    private var machineCountText: String {
        if query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return "\(machines.count) total"
        }
        let count = filteredMachines.count
        return "\(count) result\(count == 1 ? "" : "s")"
    }

    private var loadingState: some View {
        VStack(spacing: 12) {
            ProgressView()
                .progressViewStyle(CircularProgressViewStyle(tint: AeroTheme.ink))
            AeroLabel("Loading machines", size: 9, color: AeroTheme.inkSoft)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 34)
        .aeroPanel(radius: 10, fill: AeroTheme.surface)
    }

    private var emptyFactoryState: some View {
        VStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .stroke(AeroTheme.ruleStrong, lineWidth: 1)
                    .frame(width: 46, height: 46)
                Image(systemName: "gearshape")
                    .font(.system(size: 17, weight: .medium))
                    .foregroundColor(AeroTheme.inkMuted)
            }
            AeroLabel("No machines", size: 9, color: AeroTheme.inkSoft)
            Text("This factory has no machines registered yet.")
                .font(.system(size: 11.5))
                .foregroundColor(AeroTheme.inkMuted)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 34)
        .aeroPanel(radius: 10, fill: AeroTheme.surface)
    }

    private var emptyState: some View {
        VStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .stroke(AeroTheme.ruleStrong, lineWidth: 1)
                    .frame(width: 46, height: 46)
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 17, weight: .medium))
                    .foregroundColor(AeroTheme.inkMuted)
            }
            AeroLabel("No machines found", size: 9, color: AeroTheme.inkSoft)
            Text("Try a different name, code or status.")
                .font(.system(size: 11.5))
                .foregroundColor(AeroTheme.inkMuted)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 34)
        .aeroPanel(radius: 10, fill: AeroTheme.surface)
    }

    private func errorPanel(title: String, message: String, retry: @escaping () -> Void) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 10) {
                Rectangle()
                    .fill(AeroTheme.signal)
                    .frame(width: 2, height: 30)

                VStack(alignment: .leading, spacing: 4) {
                    AeroLabel(title, size: 8.5, color: AeroTheme.signal)
                    Text(message)
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundColor(AeroTheme.inkSoft)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            Button(action: retry) {
                HStack(spacing: 8) {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 10, weight: .bold))
                    Text("Retry")
                        .font(AeroType.label(9))
                        .tracking(1.4)
                }
                .foregroundColor(AeroTheme.ink)
                .padding(.horizontal, 12)
                .frame(height: 32)
                .background(
                    RoundedRectangle(cornerRadius: 5, style: .continuous)
                        .fill(AeroTheme.surfaceHigh)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 5, style: .continuous)
                        .stroke(AeroTheme.rule, lineWidth: 1)
                )
            }
            .buttonStyle(PressableButtonStyle())
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .aeroPanel(radius: 10, fill: AeroTheme.surface)
    }

    // MARK: - Machine row

    @ViewBuilder
    private func machineRow(_ machine: Machine) -> some View {
        let tint = statusTint(machine.status)
        let expanded = expandedMachineId == machine.id

        VStack(spacing: 0) {
            HStack(alignment: .center, spacing: 12) {
                statusGlyph(machine.status, tint: tint)

                VStack(alignment: .leading, spacing: 5) {
                    Text(machine.name)
                        .font(.system(size: 14.5, weight: .semibold))
                        .foregroundColor(AeroTheme.ink)
                        .lineLimit(1)

                    secondLine(machine, tint: tint, expanded: expanded)
                }

                Spacer(minLength: 4)

                readingsColumn(machine, tint: tint)
            }
            .padding(.horizontal, 14)
            .padding(.top, 13)
            .padding(.bottom, 12)
            .contentShape(Rectangle())
            .onTapGesture {
                withAnimation(.spring(response: 0.32, dampingFraction: 0.86)) {
                    expandedMachineId = expanded ? nil : machine.id
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(machine.name), \(machine.status.label)")
            .accessibilityAddTraits(.isButton)
            .accessibilityHint("Shows machine details")

            healthRibbon(machine, tint: tint)

            if expanded {
                machineDetails(machine, tint: tint)
                    .transition(.opacity)
            }
        }
        .background(AeroTheme.surface)
    }

    private func readingsColumn(_ machine: Machine, tint: Color) -> some View {
        VStack(alignment: .trailing, spacing: 4) {
            readingPill(symbol: "thermometer",
                        value: "\(Machine.reading(machine.currentTemperature))°C",
                        exceeded: machine.isTemperatureExceeded,
                        tint: tint)
            readingPill(symbol: "speaker.wave.2",
                        value: "\(Machine.reading(machine.currentNoise)) dB",
                        exceeded: machine.isNoiseExceeded,
                        tint: tint)
        }
    }

    private func readingPill(symbol: String, value: String, exceeded: Bool, tint: Color) -> some View {
        HStack(spacing: 4) {
            Image(systemName: symbol)
                .font(.system(size: 8, weight: .semibold))
            Text(value)
                .font(AeroType.number(10.5))
        }
        .foregroundColor(exceeded ? tint : AeroTheme.inkSoft)
        .padding(.horizontal, 5)
        .padding(.vertical, 2)
        .background(
            RoundedRectangle(cornerRadius: 3, style: .continuous)
                .fill(exceeded ? tint.opacity(0.12) : Color.clear)
        )
    }

    private func secondLine(_ machine: Machine, tint: Color, expanded: Bool) -> some View {
        HStack(spacing: 6) {
            AeroLabel(machine.code, size: 8.5, color: AeroTheme.inkMuted)
            metaDot

            if let detail = statusDetail(machine.status) {
                AeroLabel(detail, size: 8.5, color: tint)
            } else {
                AeroLabel(limitText(machine), size: 8.5, color: AeroTheme.inkSoft)
            }

            Spacer(minLength: 0)

            Image(systemName: "chevron.down")
                .font(.system(size: 8, weight: .bold))
                .foregroundColor(machine.status.isNormal ? AeroTheme.inkMuted : tint)
                .rotationEffect(.degrees(expanded ? 180 : 0))
        }
    }

    private func statusGlyph(_ status: MachineStatus, tint: Color) -> some View {
        Group {
            switch status {
            case .normal:
                RoundedRectangle(cornerRadius: 1.5, style: .continuous)
                    .fill(tint)
                    .frame(width: 7, height: 7)
            case .warning:
                RoundedRectangle(cornerRadius: 1.5, style: .continuous)
                    .stroke(tint, lineWidth: 1.5)
                    .frame(width: 8, height: 8)
            case .anomaly:
                Rectangle()
                    .fill(tint)
                    .frame(width: 7, height: 7)
                    .rotationEffect(.degrees(45))
            }
        }
        .frame(width: 12, height: 12)
    }

    private func healthRibbon(_ machine: Machine, tint: Color) -> some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Rectangle()
                    .fill(AeroTheme.rule.opacity(0.4))
                Rectangle()
                    .fill(tint)
                    .frame(width: geo.size.width * CGFloat(min(max((machine.operational ?? 0) / 100, 0), 1)))
            }
        }
        .frame(height: 2)
    }

    private func machineDetails(_ machine: Machine, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(spacing: 0) {
                ForEach(Array(machine.metrics.enumerated()), id: \.element.id) { index, metric in
                    HStack {
                        Text(metric.label)
                            .font(.system(size: 11, weight: .medium))
                            .foregroundColor(AeroTheme.inkSoft)
                        Spacer()
                        Text(metric.value)
                            .font(AeroType.number(11.5))
                            .foregroundColor(AeroTheme.ink)
                    }
                    .padding(.vertical, 9)

                    if index < machine.metrics.count - 1 {
                        Hairline()
                    }
                }
            }

            HStack(alignment: .top, spacing: 10) {
                Rectangle()
                    .fill(machine.status.isNormal ? AeroTheme.ruleStrong : AeroTheme.accent)
                    .frame(width: 2, height: 34)

                VStack(alignment: .leading, spacing: 4) {
                    AeroLabel("Recommended action", size: 8,
                              color: machine.status.isNormal ? AeroTheme.inkMuted : AeroTheme.accentDeep)
                    Text(machine.recommendation)
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundColor(AeroTheme.inkSoft)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(AeroTheme.surfaceHigh)
            )
        }
        .padding(.horizontal, 14)
        .padding(.top, 4)
        .padding(.bottom, 16)
        .background(AeroTheme.canvasSunken.opacity(0.5))
    }

    // MARK: - Footer

    private var footerMeta: some View {
        VStack(spacing: 10) {
            Hairline()
            HStack {
                AeroLabel("Telemetry · api.redylab.dpdns.org", size: 8, color: AeroTheme.inkMuted)
                Spacer()
                AeroLabel("v1.0", size: 8, color: AeroTheme.inkMuted)
            }
        }
    }

    // MARK: - Helpers

    private var alertCount: Int { session.activeAlertCount }

    private var uptimeText: String {
        "\(Int((session.uptimeFraction * 100).rounded()))%"
    }

    private var alertNote: String {
        switch alertCount {
        case 0: return "All within limits"
        case 1: return "1 needs action"
        default: return "\(alertCount) need action"
        }
    }

    private var operatorLabel: String {
        guard let name = session.user?.name, !name.isEmpty else { return "Ops / 01" }
        return "Op / \(name)"
    }

    private var factoryHeading: String {
        guard let factory = session.selectedFactory else { return "No factory selected" }
        if let location = factory.location, !location.isEmpty {
            return "\(factory.name) / \(location)"
        }
        return factory.name
    }

    private func limitText(_ machine: Machine) -> String {
        "Limit \(Machine.reading(machine.maxTemperature))°C · \(Machine.reading(machine.maxNoise)) dB"
    }

    private func statusDetail(_ status: MachineStatus) -> String? {
        switch status {
        case .normal:            return nil
        case .anomaly(let text): return "Anomaly · \(text)"
        case .warning(let text): return "Warning · \(text)"
        }
    }

    private func statusTint(_ status: MachineStatus) -> Color {
        switch status {
        case .normal:  return AeroTheme.ok
        case .anomaly: return AeroTheme.signal
        case .warning: return AeroTheme.amber
        }
    }
}

struct DashboardView_Previews: PreviewProvider {
    static var previews: some View {
        DashboardView(session: AppSession.preview(), onSignOut: {})
    }
}
