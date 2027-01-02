//
//  SettingsWindow.swift
//  Gnomon
//
//  Preferences sheet. Sections:
//    • Hotkeys — double-click any row to rebind.
//    • Brightness Range — Min/Max numeric fields, Reset, calibration curve.
//    • Sync Options — free-text interval (seconds), active monitor.
//    • Bug Report — opens the report form on the homepage.
//    • About — version + description.
//

import AppKit
import ReportKit
import SwiftUI

// Settings container aggregates multiple independent sections in one view, so the
// body naturally runs long. Splitting purely to satisfy line count would hurt more
// than it helps.
// swiftlint:disable type_body_length file_length
struct SettingsWindow: View {
    @Bindable var controller: AutoLoopController
    @Environment(\.dismissWindow) private var dismissWindow
    @AppStorage("brightnessMin") private var brightnessMin = 0
    @AppStorage("brightnessMax") private var brightnessMax = 100
    @AppStorage("syncIntervalSeconds") private var syncIntervalSeconds: Double = 30
    @State private var recorderBindings: [HotkeyAction: KeyBinding] = HotkeyBindingStore.load()
    @State private var recordingAction: HotkeyAction?
    @State private var intervalText = "30"
    @State private var minText = "0"
    @State private var maxText = "100"
    @State private var reportStatus: String?
    @FocusState private var intervalFocused: Bool
    @FocusState private var minFocused: Bool
    @FocusState private var maxFocused: Bool

    /// Hidden until GitHub Sponsors approves the account. To restore the link, set
    /// `URL(string:)` for github.com/sponsors/sunpark20 here and update ReportLinksTests.
    static let sponsorsURL: URL? = nil
    private static let reportTarget = ReportTarget(
        appID: "gnomon",
        displayName: "Gnomon",
        template: "gnomon-bug.yml"
    )

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                hotkeysSection
                brightnessRangeSection
                syncSection
                bugReportSection
                UpdatesSection()
                aboutSection
            }
            .padding(28)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(minWidth: 480, idealWidth: 480, idealHeight: 900)
        .background(Theme.background)
        .onChange(of: brightnessMin) { _, newValue in
            minText = String(newValue)
            pushParameters()
        }
        .onChange(of: brightnessMax) { _, newValue in
            maxText = String(newValue)
            pushParameters()
        }
        .onChange(of: syncIntervalSeconds) { _, newValue in
            controller.syncInterval = newValue
            intervalText = Self.formatInterval(newValue)
            // Immediate apply + reset timer so user sees the change take
            // effect without waiting for the previous cycle to finish.
            controller.intervalDidChange()
        }
        .onChange(of: intervalFocused) { _, isFocused in
            // Autocommit when the field loses focus, so tabbing or clicking
            // elsewhere (including the X button) applies the pending value.
            if !isFocused { commitIntervalText() }
        }
        .onChange(of: minFocused) { _, isFocused in
            if !isFocused { commitMinText() }
        }
        .onChange(of: maxFocused) { _, isFocused in
            if !isFocused { commitMaxText() }
        }
        .onAppear {
            intervalText = Self.formatInterval(syncIntervalSeconds)
            minText = String(brightnessMin)
            maxText = String(brightnessMax)
        }
        .onDisappear {
            commitIntervalText()
            commitMinText()
            commitMaxText()
        }
    }

    private var intervalIsPending: Bool {
        intervalText.trimmingCharacters(in: .whitespaces) != Self.formatInterval(syncIntervalSeconds)
    }

    /// Renders `30` as "30", `0.5` as "0.5", `12.3456` as "12.35".
    private static func formatInterval(_ value: Double) -> String {
        value.formatted(.number.grouping(.never).precision(.fractionLength(0 ... 2)))
    }

    // MARK: - Sections

    private var hotkeysSection: some View {
        SettingsSection(title: "Hotkeys", iconName: "keyboard") {
            Text("Double-click a row to reassign. Press ESC to cancel.")
                .font(.caption)
                .foregroundStyle(Theme.textSecondary)
            ForEach(HotkeyAction.allCases, id: \.self) { action in
                let current = recorderBindings[action] ?? KeyBinding.defaults[action] ?? KeyBinding(
                    modifiers: [.control, .option, .command],
                    keyCode: 0
                )
                HotkeyRow(
                    action: action,
                    binding: current,
                    isRecording: recordingAction == action,
                    onStartRecording: { recordingAction = action },
                    onCaptured: { captured in
                        recorderBindings[action] = captured
                        HotkeyBindingStore.save(recorderBindings)
                        NotificationCenter.default.post(name: .gnomonHotkeysChanged, object: nil)
                        recordingAction = nil
                    },
                    onCancel: { recordingAction = nil },
                    onClear: {
                        recorderBindings[action] = .disabled
                        HotkeyBindingStore.save(recorderBindings)
                        NotificationCenter.default.post(name: .gnomonHotkeysChanged, object: nil)
                        recordingAction = nil
                    }
                )
            }
            HStack {
                Spacer()
                Button("Reset to Defaults") {
                    HotkeyBindingStore.reset()
                    recorderBindings = KeyBinding.defaults
                    NotificationCenter.default.post(name: .gnomonHotkeysChanged, object: nil)
                }
                .buttonStyle(.borderless)
                .foregroundStyle(Theme.gold)
            }
        }
    }

    private var brightnessRangeSection: some View {
        SettingsSection(title: "Brightness Range", iconName: "sun.max") {
            HStack(alignment: .top) {
                rangeField(
                    title: "Min",
                    text: $minText,
                    isFocused: $minFocused,
                    saved: brightnessMin,
                    onSubmit: commitMinText
                )
                rangeField(
                    title: "Max",
                    text: $maxText,
                    isFocused: $maxFocused,
                    saved: brightnessMax,
                    onSubmit: commitMaxText
                )
                Spacer()
                Button("Reset") {
                    brightnessMin = 0
                    brightnessMax = 100
                }
                .buttonStyle(.borderless)
                .foregroundStyle(Theme.gold)
            }
            calibrationBlock
        }
    }

    /// Curve preview plus the points saved with the Remember button.
    private var calibrationBlock: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Calibration").font(.caption).foregroundStyle(Theme.textSecondary)
                Spacer()
                if !controller.parameters.anchors.isEmpty {
                    Button("Reset Calibration") { controller.resetCalibration() }
                        .buttonStyle(.borderless)
                        .foregroundStyle(Theme.gold)
                }
            }
            CalibrationChart(parameters: controller.parameters, currentLux: controller.currentLux)
                .frame(height: 160)
            ForEach(controller.parameters.anchors, id: \.self) { anchor in
                HStack(spacing: 6) {
                    Image(systemName: "pin.fill")
                        .foregroundStyle(Theme.gold)
                    Text("\(Int(anchor.lux.rounded())) lx → \(anchor.brightness)%")
                        .foregroundStyle(Theme.textPrimary)
                        .monospacedDigit()
                    Spacer()
                    Button(action: { controller.removeCalibrationAnchor(anchor) }, label: {
                        Image(systemName: "trash")
                            .foregroundStyle(Theme.gold)
                    })
                    .buttonStyle(.plain)
                    .help("Remove this point")
                }
                .font(.caption)
            }
        }
    }

    private func rangeField(
        title: LocalizedStringKey,
        text: Binding<String>,
        isFocused: FocusState<Bool>.Binding,
        saved: Int,
        onSubmit: @escaping () -> Void
    ) -> some View {
        let isPending = text.wrappedValue.trimmingCharacters(in: .whitespaces) != String(saved)
        return VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.caption).foregroundStyle(Theme.textSecondary)
            TextField("", text: text)
                .textFieldStyle(.roundedBorder)
                .frame(width: 70)
                .focused(isFocused)
                .overlay(
                    RoundedRectangle(cornerRadius: 6)
                        .stroke(isPending ? Theme.gold : Color.clear, lineWidth: 2)
                        .animation(.easeInOut(duration: 0.15), value: isPending)
                )
                .onSubmit(onSubmit)
                .onKeyPress(.escape) {
                    // Losing focus commits, so put the saved value back first.
                    text.wrappedValue = String(saved)
                    isFocused.wrappedValue = false
                    return .handled
                }
            pendingHint(isPending: isPending)
        }
    }

    /// Fixed-height slot so showing/hiding the hint doesn't shift surrounding layout.
    private func pendingHint(isPending: Bool) -> some View {
        HStack(spacing: 4) {
            Image(systemName: "return")
                .font(.caption2)
            Text("Press Enter")
                .font(.caption2)
        }
        .foregroundStyle(Theme.gold)
        .opacity(isPending ? 1 : 0)
    }

    private var syncSection: some View {
        SettingsSection(title: "Sync Options", iconName: "arrow.triangle.2.circlepath") {
            VStack(alignment: .leading, spacing: 4) {
                Text("Brightness Sync Interval").font(.caption).foregroundStyle(Theme.textSecondary)
                HStack(spacing: 4) {
                    TextField("30", text: $intervalText)
                        .textFieldStyle(.roundedBorder)
                        .frame(width: 70)
                        .focused($intervalFocused)
                        .overlay(
                            RoundedRectangle(cornerRadius: 6)
                                .stroke(intervalIsPending ? Theme.gold : Color.clear, lineWidth: 2)
                                .animation(.easeInOut(duration: 0.15), value: intervalIsPending)
                        )
                        .onSubmit { commitIntervalText() }
                        .onKeyPress(.escape) {
                            intervalText = Self.formatInterval(syncIntervalSeconds)
                            intervalFocused = false
                            return .handled
                        }
                    Text("s")
                        .font(.caption)
                        .foregroundStyle(Theme.textSecondary)
                    ForEach([5.0, 30.0, 60.0, 300.0], id: \.self) { preset in
                        Button("\(Int(preset))s") {
                            syncIntervalSeconds = preset
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    }
                }
            }
            ZStack(alignment: .topLeading) {
                Group {
                    Text(Self.tipTooFast)
                    Text(Self.tipTooSlow)
                    Text(Self.tipDefault)
                }
                .hidden()
                Text(intervalTip)
                    .foregroundStyle(intervalTipColor)
                    .italic(syncIntervalSeconds < 1 || syncIntervalSeconds > 3600)
            }
            .font(.caption2)
            .frame(maxWidth: .infinity, alignment: .topLeading)
        }
    }

    private var bugReportSection: some View {
        SettingsSection(title: "Bug Report", iconName: "ladybug", trailing: {
            let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "?"
            Text("v\(version)")
                .font(.caption)
                .foregroundStyle(Theme.textSecondary)
        }, content: {
            Text("Reports are not made public. Leave out personal information and raw logs.")
                .font(.caption)
                .foregroundStyle(Theme.textSecondary)
            HStack(spacing: 8) {
                Button(action: openReport) {
                    Label("Report a Problem", systemImage: "ladybug")
                        .font(.caption)
                }
                .buttonStyle(.borderedProminent)
            }
            Text("The form opens in your browser. No sign-in is needed.")
                .font(.caption2)
                .foregroundStyle(Theme.textSecondary)
            HStack(spacing: 6) {
                Button(action: { openLogsFolder() }, label: {
                    HStack(spacing: 4) {
                        Image(systemName: "folder")
                        Text("Open Logs Folder")
                    }
                    .font(.caption)
                    .foregroundStyle(Theme.gold)
                })
                .buttonStyle(.plain)
                .help("Review and redact logs before sharing them")
                Spacer()
                if let url = Self.sponsorsURL {
                    Link(destination: url) {
                        Label("Support Development", systemImage: "heart.fill")
                            .font(.caption)
                            .foregroundStyle(Theme.gold)
                    }
                    .buttonStyle(.plain)
                    .help("Sponsoring on GitHub doesn’t change any app features.")
                    .padding(.trailing, 8)
                }
                Button(action: {
                    if let url = URL(string: "https://ninjaturtle.win/#gnomon") {
                        NSWorkspace.shared.open(url)
                    }
                }, label: {
                    Image(systemName: "house")
                        .font(.caption)
                        .foregroundStyle(Theme.gold)
                })
                .buttonStyle(.plain)
                .help("Homepage")
            }
            if let reportStatus {
                Text(reportStatus)
                    .font(.caption2)
                    .foregroundStyle(Theme.gold)
            }
        })
    }

    private var aboutSection: some View {
        SettingsSection(title: "About", iconName: "info.circle") {
            let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "?"
            let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "?"
            Text("Gnomon · v\(version) (\(build))")
                .font(.caption)
                .foregroundStyle(Theme.textSecondary)
            Text("Bug reports are sent through a form on the developer's homepage.")
                .font(.caption2)
                .foregroundStyle(Theme.textSecondary)
        }
    }

    // MARK: - Helpers

    private static let tipTooFast = String(localized: "Too fast — may damage your monitor.")
    private static let tipTooSlow = String(localized: "Very slow — brightness may feel out of sync.")
    private static let tipDefault =
        String(localized: "Sudden light changes apply instantly, regardless of sync interval.")

    private var intervalTip: String {
        if syncIntervalSeconds < 1 { return Self.tipTooFast }
        if syncIntervalSeconds > 3600 { return Self.tipTooSlow }
        return Self.tipDefault
    }

    private var intervalTipColor: Color {
        if syncIntervalSeconds < 1 || syncIntervalSeconds > 3600 {
            return Theme.gold
        }
        return Theme.textSecondary
    }

    private func commitIntervalText() {
        guard intervalIsPending else { return }
        let trimmed = intervalText.trimmingCharacters(in: .whitespaces)
        let style = FloatingPointFormatStyle<Double>.number.grouping(.never)
        if let value = (try? Double(trimmed, format: style, lenient: false)) ?? Double(trimmed),
           value.isFinite, value > 0
        {
            syncIntervalSeconds = value
            intervalText = Self.formatInterval(value)
        } else {
            intervalText = Self.formatInterval(syncIntervalSeconds)
        }
    }

    private func commitMinText() {
        let trimmed = minText.trimmingCharacters(in: .whitespaces)
        if let value = Int(trimmed), value >= 0, value < brightnessMax {
            brightnessMin = value
        }
        minText = String(brightnessMin)
    }

    private func commitMaxText() {
        let trimmed = maxText.trimmingCharacters(in: .whitespaces)
        if let value = Int(trimmed), value <= 100, value > brightnessMin {
            brightnessMax = value
        }
        maxText = String(brightnessMax)
    }

    private func pushParameters() {
        let clampedMin = max(0, min(brightnessMin, brightnessMax - 1))
        let clampedMax = max(clampedMin + 1, min(brightnessMax, 100))
        // Mutate in place so calibration anchors survive a Min/Max change.
        controller.parameters.minBrightness = clampedMin
        controller.parameters.maxBrightness = clampedMax
    }

    private func openLogsFolder() {
        let url = CSVLogger.defaultLogURL().deletingLastPathComponent()
        NSWorkspace.shared.open(url)
    }

    private func openReport() {
        guard let link = Self.reportTarget.report(metadata: .current()) else {
            reportStatus = String(localized: "Could not create the report link.")
            return
        }
        showReportStatus(for: ReportOpener.open(link))
    }

    private func showReportStatus(for status: ReportOpener.Status) {
        switch status {
        case .opened:
            reportStatus = nil
            return
        case .copiedToClipboard:
            reportStatus = String(localized: "Couldn’t open the report link. The link was copied to the clipboard.")
        case .unavailable:
            reportStatus = String(localized: "Could not open or copy the report link.")
        }
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(4))
            reportStatus = nil
        }
    }
}

// swiftlint:enable type_body_length

// MARK: - Container

struct SettingsSection<Trailing: View, Content: View>: View {
    let title: LocalizedStringKey
    let iconName: String
    let trailing: Trailing
    @ViewBuilder var content: Content

    init(
        title: LocalizedStringKey,
        iconName: String,
        @ViewBuilder trailing: () -> Trailing,
        @ViewBuilder content: () -> Content
    ) {
        self.title = title
        self.iconName = iconName
        self.trailing = trailing()
        self.content = content()
    }

    init(title: LocalizedStringKey, iconName: String, @ViewBuilder content: () -> Content) where Trailing == EmptyView {
        self.title = title
        self.iconName = iconName
        trailing = EmptyView()
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Image(systemName: iconName)
                    .foregroundStyle(Theme.gold)
                Text(title)
                    .font(.headline)
                    .foregroundStyle(Theme.textPrimary)
                Spacer()
                trailing
            }
            VStack(alignment: .leading, spacing: 10) {
                content
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.cardBackground)
            .clipShape(RoundedRectangle(cornerRadius: 12))
        }
    }
}
