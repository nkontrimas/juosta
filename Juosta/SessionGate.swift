import LocalAuthentication
import Security
import UIKit
import WebKit

/// The keychain stores the biometric enrollment state, never a server credential.
private enum Enrollment {
    static var query: [String: Any] {
        [kSecClass as String: kSecClassGenericPassword,
         kSecAttrService as String: (Bundle.main.bundleIdentifier ?? "Juosta") + ".device-unlock",
         kSecAttrAccount as String: "biometric-domain"]
    }

    static func read() -> (OSStatus, Data?) {
        var q = query
        q[kSecReturnData as String] = true
        var result: CFTypeRef?
        let status = SecItemCopyMatching(q as CFDictionary, &result)
        return (status, result as? Data)
    }

    static func save(_ value: Data) -> Bool {
        var q = query
        q[kSecValueData as String] = value
        q[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        return SecItemAdd(q as CFDictionary, nil) == errSecSuccess
    }

    static func remove() -> Bool {
        let status = SecItemDelete(query as CFDictionary)
        return status == errSecSuccess || status == errSecItemNotFound
    }
}

final class SessionGate {
    private weak var mainWindow: UIWindow?
    private var cover: UIWindow?
    private var context: LAContext?
    private var locked = true
    private var backgrounded = false
    private var resetting = false
    private var showAutomaticPrompt = true
    private var deferredEnrollment = false
    private let skipped = "juosta.device-unlock.skip"
    private let accent = UIColor(red: 0.20, green: 0.35, blue: 0.39, alpha: 1)
    private var workspace: WorkspaceViewController? { mainWindow?.rootViewController as? WorkspaceViewController }

    init(window: UIWindow) { mainWindow = window }

    private func biometricName(_ context: LAContext) -> String {
        switch context.biometryType {
        case .faceID: return "Face ID"
        case .touchID: return "Touch ID"
        default: return "Device biometrics"
        }
    }

    func active() {
        backgrounded = false
        guard !resetting, context == nil else { return }
        if locked {
            let (status, _) = Enrollment.read()
            if status == errSecItemNotFound { unlock(); return }
            displayLock()
            if showAutomaticPrompt && status == errSecSuccess {
                showAutomaticPrompt = false
                authenticate(enrolling: false)
            }
        } else {
            hideCover()
            if deferredEnrollment { deferredEnrollment = false; authenticatedPage() }
        }
    }

    func inactive() {
        if cover == nil { showCover(interactive: false) }
    }

    func background() {
        backgrounded = true
        let current = context
        context = nil
        current?.invalidate()
        locked = true
        showAutomaticPrompt = true
        showCover(interactive: false)
    }

    private func unlock() {
        locked = false
        if workspace == nil {
            let vc = WorkspaceViewController()
            vc.gate = self
            mainWindow?.rootViewController = vc
        }
        hideCover()
    }

    private func hideCover() {
        cover?.isHidden = true
        cover = nil
        mainWindow?.makeKeyAndVisible()
    }

    private func showCover(interactive: Bool, reason: String? = nil) {
        guard let scene = mainWindow?.windowScene else { return }
        let window = cover ?? UIWindow(windowScene: scene)
        let vc = UIViewController()
        vc.view.backgroundColor = accent
        let symbol = UIImageView(image: UIImage(systemName: interactive ? "lock" : "diamond"))
        symbol.tintColor = .white
        symbol.contentMode = .scaleAspectFit
        symbol.heightAnchor.constraint(equalToConstant: 38).isActive = true
        let title = UILabel()
        title.text = "juosta."
        title.textColor = .white
        title.textAlignment = .center
        title.font = UIFont(name: "Georgia", size: 44) ?? .preferredFont(forTextStyle: .largeTitle)
        let stack = UIStackView(arrangedSubviews: [symbol, title])
        stack.axis = .vertical
        stack.spacing = 12
        if interactive {
            let probe = LAContext()
            _ = probe.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: nil)
            let name = biometricName(probe)
            let label = UILabel()
            label.text = reason ?? "Unlock your workspace."
            label.textAlignment = .center
            label.textColor = .white
            label.font = .preferredFont(forTextStyle: .body)
            label.numberOfLines = 0
            stack.addArrangedSubview(label)
            let primary = UIButton(primaryAction: UIAction(title: "Unlock with " + name) { [weak self] _ in self?.authenticate(enrolling: false) })
            var config = UIButton.Configuration.filled()
            config.baseBackgroundColor = .white
            config.baseForegroundColor = accent
            primary.configuration = config
            primary.setTitle("Unlock with " + name, for: .normal)
            stack.addArrangedSubview(primary)
            let fresh = UIButton(primaryAction: UIAction(title: "Sign in again with email") { [weak self] _ in self?.confirmFreshSession() })
            fresh.tintColor = .white
            fresh.heightAnchor.constraint(greaterThanOrEqualToConstant: 44).isActive = true
            stack.addArrangedSubview(fresh)
        }
        stack.translatesAutoresizingMaskIntoConstraints = false
        let scroll = UIScrollView()
        scroll.translatesAutoresizingMaskIntoConstraints = false
        vc.view.addSubview(scroll)
        scroll.addSubview(stack)
        let safe = vc.view.safeAreaLayoutGuide
        let center = stack.centerYAnchor.constraint(equalTo: scroll.frameLayoutGuide.centerYAnchor)
        center.priority = .defaultLow
        NSLayoutConstraint.activate([
            scroll.leadingAnchor.constraint(equalTo: safe.leadingAnchor), scroll.trailingAnchor.constraint(equalTo: safe.trailingAnchor),
            scroll.topAnchor.constraint(equalTo: safe.topAnchor), scroll.bottomAnchor.constraint(equalTo: safe.bottomAnchor),
            scroll.contentLayoutGuide.widthAnchor.constraint(equalTo: scroll.frameLayoutGuide.widthAnchor),
            stack.leadingAnchor.constraint(equalTo: scroll.contentLayoutGuide.leadingAnchor, constant: 24),
            stack.trailingAnchor.constraint(equalTo: scroll.contentLayoutGuide.trailingAnchor, constant: -24),
            stack.topAnchor.constraint(greaterThanOrEqualTo: scroll.contentLayoutGuide.topAnchor, constant: 10),
            stack.bottomAnchor.constraint(equalTo: scroll.contentLayoutGuide.bottomAnchor, constant: -10), center
        ])
        window.windowLevel = UIWindow.Level(rawValue: UIWindow.Level.alert.rawValue + 1)
        window.rootViewController = vc
        cover = window
        window.makeKeyAndVisible()
    }

    private func displayLock(_ reason: String? = nil) {
        showCover(interactive: true, reason: reason)
    }

    func authenticatedPage() {
        guard !locked, !resetting, !UserDefaults.standard.bool(forKey: skipped),
              Enrollment.read().0 == errSecItemNotFound else { return }
        guard mainWindow?.windowScene?.activationState == .foregroundActive, cover == nil else {
            deferredEnrollment = true
            return
        }
        let probe = LAContext()
        guard probe.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: nil) else { return }
        offerEnrollment(name: biometricName(probe))
    }

    func manage() {
        guard !locked, context == nil, let vc = workspace, vc.presentedViewController == nil else { return }
        let probe = LAContext()
        let available = probe.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: nil)
        let name = biometricName(probe)
        if Enrollment.read().0 == errSecSuccess {
            let alert = UIAlertController(title: "Device unlock", message: "Biometric unlock is enabled on this iPhone.", preferredStyle: .alert)
            alert.addAction(UIAlertAction(title: "Keep enabled", style: .cancel))
            alert.addAction(UIAlertAction(title: "Turn off", style: .destructive) { [weak self] _ in self?.authenticate(enrolling: false, disabling: true) })
            vc.present(alert, animated: true)
        } else if available { offerEnrollment(name: name) }
        else { notify("Device unlock unavailable", "Set up Face ID or Touch ID in iPhone Settings and allow Juosta to use it.") }
    }

    private func offerEnrollment(name: String) {
        guard let vc = workspace, vc.presentedViewController == nil, context == nil else { return }
        let alert = UIAlertController(title: "Use " + name + " for Juosta?",
            message: "Unlock this device’s signed-in workspace when you return. An expired sandbox session needs a new email code.",
            preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "Not now", style: .cancel) { [weak self] _ in
            if let key = self?.skipped { UserDefaults.standard.set(true, forKey: key) }
        })
        alert.addAction(UIAlertAction(title: "Enable " + name, style: .default) { [weak self] _ in self?.authenticate(enrolling: true) })
        vc.present(alert, animated: true)
    }

    private func authenticate(enrolling: Bool, disabling: Bool = false) {
        guard !backgrounded, !resetting, context == nil else { return }
        let auth = LAContext()
        auth.localizedFallbackTitle = ""
        var error: NSError?
        guard auth.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &error) else {
            if locked { displayLock(error?.localizedDescription) }
            else { notify("Device unlock unavailable", error?.localizedDescription ?? "Check your biometric settings.") }
            return
        }
        context = auth
        let reason = enrolling ? "Enable biometric unlock for Juosta." : (disabling ? "Turn off biometric unlock for Juosta." : "Unlock your Juosta workspace.")
        auth.evaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, localizedReason: reason) { [weak self] success, _ in
            DispatchQueue.main.async {
                guard let self, self.context === auth else { return }
                self.context = nil
                guard !self.backgrounded else { return }
                guard success, let state = auth.evaluatedPolicyDomainState else {
                    if self.locked { self.displayLock("Workspace locked. Try again or sign in with email.") }
                    else { self.hideCover() }
                    return
                }
                if enrolling {
                    self.hideCover()
                    if !Enrollment.save(state) { self.notify("Device unlock unavailable", "Juosta couldn’t save your preference. Try again in Account.") }
                    return
                }
                let (status, saved) = Enrollment.read()
                guard status == errSecSuccess, saved == state else {
                    self.locked = true
                    self.displayLock("Your biometric settings changed. Sign in again with email.")
                    return
                }
                if disabling {
                    self.hideCover()
                    if Enrollment.remove() { UserDefaults.standard.set(true, forKey: self.skipped) }
                    else { self.notify("Device unlock is still on", "Try again in Account.") }
                } else { self.unlock() }
            }
        }
    }

    private func notify(_ title: String, _ message: String) {
        guard let vc = workspace, vc.presentedViewController == nil else { return }
        let alert = UIAlertController(title: title, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default))
        vc.present(alert, animated: true)
    }

    private func confirmFreshSession() {
        guard locked, !resetting, context == nil, let screen = cover?.rootViewController else { return }
        let alert = UIAlertController(title: "Start a new sign-in?",
            message: "This clears Juosta’s website data on this iPhone and turns off biometric unlock. Saved sandbox records stay in your account.",
            preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        alert.addAction(UIAlertAction(title: "Start sign-in", style: .default) { [weak self] _ in self?.freshSession() })
        screen.present(alert, animated: true)
    }

    private func freshSession() {
        resetting = true
        workspace?.stopForFreshSignIn()
        mainWindow?.rootViewController = UIViewController()
        showCover(interactive: false)
        let store = WKWebsiteDataStore.default()
        store.removeData(ofTypes: WKWebsiteDataStore.allWebsiteDataTypes(), modifiedSince: .distantPast) { [weak self] in
            guard let self else { return }
            self.resetting = false
            guard Enrollment.remove() else { self.displayLock("Please try starting a new sign-in again."); return }
            UserDefaults.standard.removeObject(forKey: self.skipped)
            if !self.backgrounded { self.unlock() }
        }
    }
}
