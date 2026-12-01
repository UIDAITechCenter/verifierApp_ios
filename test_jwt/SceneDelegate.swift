//
//  SceneDelegate.swift
//  test_jwt
//
//  Created by Diksha Verma on 10/03/25.
//

import UIKit

class SceneDelegate: UIResponder, UIWindowSceneDelegate {

    var window: UIWindow?
    var rootVC: UIViewController?


    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options connectionOptions: UIScene.ConnectionOptions) {
        // Use this method to optionally configure and attach the UIWindow `window` to the provided UIWindowScene `scene`.
        // If using a storyboard, the `window` property will automatically be initialized and attached to the scene.
        // This delegate does not imply the connecting scene or session are new (see `application:configurationForConnectingSceneSession` instead).
        guard let windowScene = (scene as? UIWindowScene) else { return }
        
        let window = UIWindow(windowScene: windowScene)
        let rootvc = RootBuilder.buildRootModule()
//        let rootViewController = ViewController()
        let navigationController = UINavigationController(rootViewController: rootvc)
        
        window.rootViewController = navigationController
        self.window = window
        window.makeKeyAndVisible()
    }

    private func setRootViewController() {
        let rootvc = RootBuilder.buildRootModule()
        self.rootVC = rootvc

        self.window = UIWindow(frame: UIScreen.main.bounds)
        self.window?.isHidden = false
        self.window?.rootViewController = rootvc
        self.window?.makeKey()
    }

    
    func sceneDidDisconnect(_ scene: UIScene) {
        // Called as the scene is being released by the system.
        // This occurs shortly after the scene enters the background, or when its session is discarded.
        // Release any resources associated with this scene that can be re-created the next time the scene connects.
        // The scene may re-connect later, as its session was not necessarily discarded (see `application:didDiscardSceneSessions` instead).
    }

    func sceneDidBecomeActive(_ scene: UIScene) {
        // Called when the scene has moved from an inactive state to an active state.
        // Use this method to restart any tasks that were paused (or not yet started) when the scene was inactive.
    }

    func sceneWillResignActive(_ scene: UIScene) {
        // Called when the scene will move from an active state to an inactive state.
        // This may occur due to temporary interruptions (ex. an incoming phone call).
    }

    func sceneWillEnterForeground(_ scene: UIScene) {
        // Called as the scene transitions from the background to the foreground.
        // Use this method to undo the changes made on entering the background.
    }

    func sceneDidEnterBackground(_ scene: UIScene) {
        // Called as the scene transitions from the foreground to the background.
        // Use this method to save data, release shared resources, and store enough scene-specific state information
        // to restore the scene back to its current state.
    }

    func scene(_ scene: UIScene, openURLContexts URLContexts: Set<UIOpenURLContext>) {
        if let url = URLContexts.first?.url {
            
            print("url incoming: \(url)")

             var rootViewController = window?.rootViewController

                // Traverse through navigation controllers if present
                while let navigationController = rootViewController as? UINavigationController {
                    rootViewController = navigationController.topViewController
                }

            if let yourViewController = rootViewController as? VerificationScreenViewController {
                    yourViewController.handleURL(url)
                }
        }
        
    }
    
//    func scene(_ scene: UIScene,
//               continue userActivity: NSUserActivity) {
//
//        guard userActivity.activityType == NSUserActivityTypeBrowsingWeb,
//              let url = userActivity.webpageURL else {
//            return
//        }
//
//        print("Universal Link received:", url)
//        var rootViewController = window?.rootViewController
//
//        while let nav = rootViewController as? UINavigationController {
//            rootViewController = nav.topViewController
//        }
//
//        if let vc = rootViewController as? VerificationScreenViewController {
//            vc.handleUniversalLink(url)
//        }
//    }

}

