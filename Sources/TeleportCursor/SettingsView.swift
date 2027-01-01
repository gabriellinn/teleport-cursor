import SwiftUI
import TeleportCore

struct SettingsView: View {
    @ObservedObject var settings: Settings

    var body: some View {
        Form {
            Section {
                LabeledContent {
                    HStack {
                        if settings.shortcut != .standard, !settings.isRecording {
                            Button("Reset", action: settings.resetShortcut)
                                .buttonStyle(.link)
                        }
                        Button(action: settings.toggleRecording) {
                            Text(settings.isRecording ? "Press keys…" : settings.shortcut.label)
                                .frame(minWidth: 90)
                        }
                        .accessibilityLabel(settings.isRecording
                            ? "Recording shortcut" : "Change shortcut, \(settings.shortcut.label)")
                    }
                } label: {
                    Text("Shortcut")
                    if let error = settings.shortcutError {
                        Text(error).foregroundColor(.red)
                    } else {
                        Text(settings.isRecording ? "Esc cancels." : "Click to change it.")
                    }
                }

                Toggle(isOn: $settings.showsHighlight) {
                    Text("Highlight cursor on arrival")
                    Text("Shows a ring where the cursor lands.")
                }

                Toggle(isOn: Binding(get: { settings.focusesWindow },
                                     set: { settings.setFocusesWindow($0) })) {
                    Text("Focus window on arrival")
                    Text("Typing goes to the window under the cursor.")
                    if settings.focusesWindow, !settings.picksExactWindow {
                        Button("Allow Accessibility to tell apart windows of the same app…",
                               action: WindowFocuser.requestPermission)
                            .buttonStyle(.link)
                            .font(.subheadline)
                    }
                }
            }

            Section {
                Toggle(isOn: $settings.edgeOptions.isOn) {
                    Text("Teleport at screen edges")
                    Text("Push past an outer edge to come out on the other side.")
                }

                if settings.edgeOptions.isOn {
                    Picker("Active", selection: $settings.edgeOptions.trigger) {
                        ForEach(EdgeOptions.Trigger.allCases, id: \.self) { Text($0.label) }
                    }

                    LabeledContent("Edges") {
                        HStack(spacing: 14) {
                            ForEach(TeleportCore.Edge.allCases, id: \.self) { edge in
                                Toggle(edge.rawValue.capitalized, isOn: includes(edge))
                            }
                        }
                        .toggleStyle(.checkbox)
                    }

                    Toggle(isOn: $settings.edgeOptions.showsGlow) {
                        Text("Edge glow")
                        Text("Lights up an edge you can cross as the cursor gets close.")
                    }
                }
            }

            Section {
                Toggle(isOn: Binding(get: { settings.opensAtLogin },
                                     set: { settings.setOpensAtLogin($0) })) {
                    Text("Open at login")
                    if let error = settings.loginError {
                        Text(error).foregroundColor(.red)
                    }
                }

                LabeledContent {
                    Button("Forget", action: settings.forgetPositions)
                        .disabled(!settings.hasSavedPositions)
                } label: {
                    Text("Saved positions")
                    Text("After forgetting, the next jump goes to the center.")
                }
            }
        }
        .formStyle(.grouped)
        .toggleStyle(.switch)
        .frame(width: 440)
        .fixedSize()
    }

    private func includes(_ edge: TeleportCore.Edge) -> Binding<Bool> {
        Binding(get: { settings.edgeOptions.edges.contains(edge) },
                set: { isOn in
                    if isOn {
                        settings.edgeOptions.edges.insert(edge)
                    } else {
                        settings.edgeOptions.edges.remove(edge)
                    }
                })
    }
}
