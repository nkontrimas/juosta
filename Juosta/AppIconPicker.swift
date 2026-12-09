import SwiftUI
import UIKit

@MainActor
struct AppIconPicker: View {
    private struct Theme: Identifiable {
        let id: String
        let name: String
    }

    private static let themes = [
        Theme(id: "Giria", name: "Giria"),
        Theme(id: "Jura", name: "Jūra"),
        Theme(id: "Lietuva", name: "Lietuva"),
        Theme(id: "Aidas", name: "Aidas"),
        Theme(id: "Sodai", name: "Sodai")
    ]

    @Environment(\.dismiss) private var dismiss
    @State private var selectedIcon = Self.displayedIcon
    @State private var changingIcon = false
    @State private var showError = false

    var body: some View {
        NavigationStack {
            List {
                if UIApplication.shared.supportsAlternateIcons {
                    ForEach(Self.themes) { theme in
                        Section {
                            HStack(spacing: 16) {
                                let isDefaultTheme = theme.id == "Lietuva"
                                iconButton(isDefaultTheme ? nil : theme.id + "Light",
                                           label: isDefaultTheme ? "Light · Default" : "Light",
                                           accessibilityLabel: theme.name + (isDefaultTheme ? ", Light, Default" : ", Light"))
                                iconButton(theme.id + "Dark", label: "Dark", accessibilityLabel: theme.name + ", Dark")
                            }
                            .padding(.vertical, 4)
                        } header: {
                            Text(theme.name).textCase(nil)
                        }
                    }
                    Section {
                        Text("Your Home Screen icon is a separate preference from your workspace appearance.")
                            .foregroundStyle(.secondary)
                    }
                } else {
                    Text("App icon changes are unavailable on this device.")
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("App icon")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .alert("Couldn’t change app icon", isPresented: $showError) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("Try selecting the icon again.")
            }
        }
    }

    private func iconButton(_ iconName: String?, label: String, accessibilityLabel: String) -> some View {
        let isSelected = selectedIcon == iconName
        return Button {
            changeIcon(to: iconName)
        } label: {
            VStack(spacing: 8) {
                Image("Preview" + (iconName ?? "Default"))
                    .resizable()
                    .scaledToFit()
                    .frame(width: 64, height: 64)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .overlay(alignment: .bottomTrailing) {
                        if isSelected {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.system(size: 20, weight: .semibold))
                                .symbolRenderingMode(.palette)
                                .foregroundStyle(.white, Color.accentColor)
                                .background(Circle().fill(.white))
                                .offset(x: 4, y: 4)
                        }
                    }
                    .accessibilityHidden(true)
                Text(label)
                    .font(.subheadline)
                    .foregroundStyle(.primary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 6)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(changingIcon)
        .accessibilityLabel(accessibilityLabel)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func changeIcon(to name: String?) {
        guard !changingIcon, UIApplication.shared.alternateIconName != name else { return }
        changingIcon = true
        UIApplication.shared.setAlternateIconName(name) { error in
            DispatchQueue.main.async {
                selectedIcon = Self.displayedIcon
                changingIcon = false
                showError = error != nil
            }
        }
    }

    private static var displayedIcon: String? {
        let icon = UIApplication.shared.alternateIconName
        // Build 5 offered the same artwork under an alternate name.
        return icon == "LietuvaLight" ? nil : icon
    }
}
