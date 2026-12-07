import AppKit
import QuartzCore
import SwiftUI
import KeyboardShortcuts

struct SettingsView: View {
    @ObservedObject var state = AppState.shared

    @State private var displayNames = Self.connectedDisplayNames
    @State private var targetFrame: CGRect?

    var body: some View {
        TabView {
            shortcutsTab
                .tabItem { Label("Shortcuts", systemImage: "keyboard") }
            appearanceTab
                .tabItem { Label("Appearance", systemImage: "paintpalette") }
            layoutTab
                .tabItem { Label("Layout", systemImage: "uiwindow.split.2x1") }
        }
        .padding(20)
        .frame(minWidth: 500, idealWidth: 560, maxWidth: .infinity,
               minHeight: 450, idealHeight: 560, maxHeight: .infinity)
    }

    var shortcutsTab: some View {
        Form {
            Section {
                KeyboardShortcuts.Recorder("Fullscreen", name: .positionFullscreen)
                KeyboardShortcuts.Recorder("Top Left", name: .positionTopLeft)
                KeyboardShortcuts.Recorder("Top Right", name: .positionTopRight)
                KeyboardShortcuts.Recorder("Bottom Left", name: .positionBottomLeft)
                KeyboardShortcuts.Recorder("Bottom Right", name: .positionBottomRight)
            } header: { Text("Positions") }

            Section {
                KeyboardShortcuts.Recorder("Hide Overlay", name: .hideOverlay)
                KeyboardShortcuts.Recorder("Hide Overlay (Alternate)", name: .hideOverlayAlternate)
            } header: { Text("Hide Shortcuts") }
        }
        .padding()
    }

    var appearanceTab: some View {
        Form {
            Section {
                ColorPicker("Border Color", selection: Binding(get: { Color(hex: state.borderColorHex) }, set: { state.borderColorHex = $0.toHex() }))
                ColorPicker("Fill Color", selection: Binding(get: { Color(hex: state.fillColorHex) }, set: { state.fillColorHex = $0.toHex() }))

                Slider(value: $state.fillOpacity, in: 0...1) {
                    Text("Fill Opacity")
                }
            } header: { Text("Colors") }

            Section {
                Stepper(value: $state.borderWidth, in: 1...10) {
                    Text("Border Width: \(Int(state.borderWidth)) pt")
                }

                Picker("Border Style", selection: $state.borderStyle) {
                    Text("Solid").tag(0)
                    Text("Dashed").tag(1)
                    Text("Dotted").tag(2)
                }
                
                Slider(value: $state.cornerRadius, in: 0...500) {
                    Text("Corner Radius: \(Int(state.cornerRadius)) pt")
                }
            } header: { Text("Border") }

            Section {
                Toggle("Show Label", isOn: $state.showLabel)
            } header: { Text("Labels") }
            
            Section {
                Slider(value: $state.delayMs, in: 0...5000) {
                    Text("Delay: \(Int(state.delayMs)) ms")
                }
                Slider(value: $state.fadeInDurationMs, in: 0...2000) {
                    Text("Fade-in Duration: \(Int(state.fadeInDurationMs)) ms")
                }
            } header: { Text("Animation") }
        }
        .padding()
    }

    private static var connectedDisplayNames: [String] {
        Array(Set(NSScreen.screens.map(\.localizedName))).sorted()
    }

    private var selectedDisplayIsDisconnected: Bool {
        !state.targetDisplayName.isEmpty && !displayNames.contains(state.targetDisplayName)
    }

    var layoutTab: some View {
        let displaySize = targetFrame?.size ?? state.targetScreen?.frame.size ?? .zero
        return Form {
            Section("Display") {
                Picker("Show overlay on", selection: $state.targetDisplayName) {
                    Text("Primary Display").tag("")
                    ForEach(displayNames, id: \.self) { name in
                        Text(name).tag(name)
                    }
                    if selectedDisplayIsDisconnected {
                        Text("\(state.targetDisplayName) (Disconnected)").tag(state.targetDisplayName)
                    }
                }
                if selectedDisplayIsDisconnected {
                    Text("The overlay uses the primary display until the selected display reconnects.")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
            }

            Section("Shared Overlay Size") {
                HStack(spacing: 16) {
                    LabeledContent("Width") {
                        dimensionField("Width in points", value: dimensionBinding(\.overlayWidth))
                    }
                    LabeledContent("Height") {
                        dimensionField("Height in points", value: dimensionBinding(\.overlayHeight))
                    }
                    Text("pt")
                        .foregroundStyle(.secondary)
                }
                Text("All four corners share this size. Fullscreen fills the selected display.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }

            Section("Positions") {
                Text("X and Y locate the overlay’s top-left corner in points. On the display, (0, 0) is top-left.")
                    .font(.callout)
                    .foregroundStyle(.secondary)

                Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 6) {
                    GridRow {
                        Color.clear.frame(width: 0, height: 0)
                            .accessibilityHidden(true)
                        Text("X (pt)")
                        Text("Y (pt)")
                    }
                    .font(.caption)
                    .foregroundStyle(.secondary)

                    ForEach(OverlayPosition.corners) { position in
                        GridRow {
                            Text(position.rawValue)
                            dimensionField("\(position.rawValue) X in points", value: coordinateBinding(\.x, for: position, on: displaySize))
                            dimensionField("\(position.rawValue) Y in points", value: coordinateBinding(\.y, for: position, on: displaySize))
                        }
                    }
                }
            }
        }
        .formStyle(.grouped)
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didChangeScreenParametersNotification)) { _ in
            displayNames = Self.connectedDisplayNames
            targetFrame = state.targetScreen?.frame
        }
        .onChange(of: state.targetDisplayName) { _ in
            targetFrame = state.targetScreen?.frame
        }
        .onAppear {
            displayNames = Self.connectedDisplayNames
            targetFrame = state.targetScreen?.frame
        }
    }

    private func coordinateBinding(
        _ coordinate: WritableKeyPath<CGPoint, CGFloat>,
        for position: OverlayPosition,
        on displaySize: CGSize
    ) -> Binding<Double> {
        Binding {
            state.origin(for: position, on: displaySize)[keyPath: coordinate]
        } set: { value in
            var origin = state.origin(for: position, on: displaySize)
            guard origin[keyPath: coordinate] != value else { return }
            origin[keyPath: coordinate] = value
            state.setOrigin(origin, for: position)
        }
    }

    private func dimensionBinding(_ dimension: ReferenceWritableKeyPath<AppState, Double>) -> Binding<Double> {
        Binding {
            state[keyPath: dimension]
        } set: { value in
            state.setOverlayDimension(dimension, to: value)
        }
    }

    private func dimensionField(_ title: String, value: Binding<Double>) -> some View {
        LayoutNumberField(title: title, value: value)
    }
}

private struct LayoutNumberField: View {
    let title: String
    @Binding var value: Double
    var body: some View {
        HStack(spacing: 4) {
            DraggableNumberField(title: title, value: $value)
                .frame(width: 64)

            Stepper(title, value: $value, step: 1)
                .labelsHidden()
                .accessibilityLabel(title)
        }
    }
}

private struct DraggableNumberField: NSViewRepresentable {
    let title: String
    @Binding var value: Double

    func makeNSView(context: Context) -> NumberTextField {
        let field = NumberTextField()
        field.isEditable = true
        field.isSelectable = true
        field.isBezeled = true
        field.bezelStyle = .roundedBezel
        field.alignment = .right
        field.font = .monospacedDigitSystemFont(ofSize: NSFont.systemFontSize, weight: .regular)
        field.setAccessibilityLabel(title)
        field.toolTip = "Drag up or down to adjust, or click to type."
        return field
    }

    func updateNSView(_ field: NumberTextField, context: Context) {
        field.onValueChange = { value = $0 }
        field.applyValue(value)
    }
}

private final class NumberTextField: NSTextField {
    var onValueChange: ((Double) -> Void)?
    private var displayedValue: Double?

    func applyValue(_ value: Double) {
        guard displayedValue != value else { return }
        displayedValue = value
        let text = value.formatted()
        stringValue = text
        if let editor = currentEditor() {
            editor.string = text
            editor.needsDisplay = true
        }
        needsDisplay = true
    }

    var number: Double? {
        let text = currentEditor()?.string ?? stringValue
        return try? Double(text, format: .number)
    }

    override func textDidEndEditing(_ notification: Notification) {
        let enteredValue = number
        super.textDidEndEditing(notification)
        if let enteredValue, enteredValue.isFinite {
            displayedValue = enteredValue
            onValueChange?(enteredValue)
        }
    }

    override func hitTest(_ point: NSPoint) -> NSView? {
        guard let hit = super.hitTest(point) else { return nil }
        return NSApp.currentEvent?.type == .leftMouseDown ? self : hit
    }

    override func mouseDown(with event: NSEvent) {
        guard event.clickCount == 1, let window, let initialValue = number,
              let next = window.nextEvent(matching: [.leftMouseDragged, .leftMouseUp],
                                          until: .distantFuture, inMode: .eventTracking, dequeue: false),
              next.type == .leftMouseDragged else {
            super.mouseDown(with: event)
            return
        }

        let origin = event.locationInWindow
        let first = next.locationInWindow
        guard abs(first.y - origin.y) > abs(first.x - origin.x) else {
            super.mouseDown(with: event)
            return
        }

        while let tracking = window.nextEvent(matching: [.leftMouseDragged, .leftMouseUp],
                                              until: .distantFuture, inMode: .eventTracking, dequeue: true),
              tracking.type == .leftMouseDragged {
            let adjustment = Double((tracking.locationInWindow.y - origin.y) / 4).rounded(.towardZero)
            let newValue = initialValue + adjustment
            if newValue != displayedValue {
                applyValue(newValue)
                // The normal redraw waits for this mouse-tracking loop to finish.
                window.displayIfNeeded()
                CATransaction.flush()
                onValueChange?(newValue)
            }
        }
    }
}
