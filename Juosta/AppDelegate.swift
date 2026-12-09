import UIKit

@main
final class AppDelegate: UIResponder, UIApplicationDelegate {
    func application(
        _ application: UIApplication,
        configurationForConnecting session: UISceneSession,
        options: UIScene.ConnectionOptions
    ) -> UISceneConfiguration {
        let configuration = UISceneConfiguration(name: "Juosta", sessionRole: session.role)
        configuration.delegateClass = SceneDelegate.self
        return configuration
    }
}

final class SceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?
    private var gate: SessionGate?

    func scene(_ scene: UIScene, willConnectTo session: UISceneSession,
               options connectionOptions: UIScene.ConnectionOptions) {
        guard let scene = scene as? UIWindowScene else { return }
        let window = UIWindow(windowScene: scene)
        let launch = UIViewController()
        launch.view.backgroundColor = UIColor(red: 0.20, green: 0.35, blue: 0.39, alpha: 1)
        window.rootViewController = launch
        gate = SessionGate(window: window)
        self.window = window
        window.makeKeyAndVisible()
    }

    func sceneDidBecomeActive(_ scene: UIScene) { gate?.active() }
    func sceneWillResignActive(_ scene: UIScene) { gate?.inactive() }
    func sceneDidEnterBackground(_ scene: UIScene) { gate?.background() }
}
