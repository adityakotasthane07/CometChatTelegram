//
//  AppDelegate.swift
//  CometChatTelegram
//
//  Created by Aditya on 05/01/26.
//

import UIKit
import CometChatSDK

@main
class AppDelegate: UIResponder, UIApplicationDelegate {
    
    var window: UIWindow?



    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        let appId: String = "16738414fe6a4acbb"
        let region: String = "IN"
        
        let mySettings = AppSettings.AppSettingsBuilder()
            .subscribePresenceForAllUsers()
            .setRegion(region: region)
            .autoEstablishSocketConnection(true)
            .build()
        
        CometChat.init(
            appId: appId,
            appSettings: mySettings,
            onSuccess: { [weak self] isSuccess in
                if isSuccess {
                    print("✅ CometChat SDK initialized successfully")
                    
                    // 👉 IMPORTANT: Set login delegate AFTER init
                    CometChat.logindelegate = self
                }
            },
            onError: { error in
                print("❌ CometChat SDK init failed: \(error.errorDescription)")
            }
        )
        
        return true
    }

    // MARK: UISceneSession Lifecycle

    func application(_ application: UIApplication, configurationForConnecting connectingSceneSession: UISceneSession, options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        // Called when a new scene session is being created.
        // Use this method to select a configuration to create the new scene with.
        return UISceneConfiguration(name: "Default Configuration", sessionRole: connectingSceneSession.role)
    }

    func application(_ application: UIApplication, didDiscardSceneSessions sceneSessions: Set<UISceneSession>) {
        // Called when the user discards a scene session.
        // If any sessions were discarded while the application was not running, this will be called shortly after application:didFinishLaunchingWithOptions.
        // Use this method to release any resources that were specific to the discarded scenes, as they will not return.
    }


}

extension AppDelegate: CometChatLoginDelegate {

    func onLoginSuccess(_ user: User) {
        print("✅ Delegate: Login success - \(user.uid ?? "")")
    }

    func onLoginFailure(_ exception: CometChatException) {
        print("❌ Delegate: Login failed - \(exception.errorDescription)")
    }

    func onLogoutSuccess() {
        print("🚪 Delegate: Logout success")
    }

    func onLogoutFailure(_ exception: CometChatException) {
        print("❌ Delegate: Logout failed - \(exception.errorDescription)")
    }

    func onSessionExpired() {
        print("⛔ Delegate: Session expired")
        // Redirect to login screen if needed
    }
}
