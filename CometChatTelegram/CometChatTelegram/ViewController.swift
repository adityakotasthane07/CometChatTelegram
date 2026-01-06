//
//  ViewController.swift
//  CometChatTelegram
//
//  Created by Aditya on 05/01/26.
//

import UIKit
import CometChatSDK

class ViewController: UIViewController {
    
    let authKey = "8d4b06da88919f92744057c36f7f29335f262371"
    
    override func viewDidLoad() {
        super.viewDidLoad()
        // Do any additional setup after loading the view.
    }
    
    @IBAction func onTapLogin(_ sender: Any) {
        print("Login button tapped")
        
        let uid = "aditya0703"
        // Just log in; user is already created in your CometChat dashboard.
        login(uid: uid)
    }
    
    func login(uid: String) {
        // Clear any previous session so we always use a fresh token.
        if CometChat.getLoggedInUser() != nil {
            CometChat.logout(
                onSuccess: { [weak self] _ in
                    self?.performLogin(uid: uid)
                },
                onError: { [weak self] _ in
                    // Even if logout fails, try login again.
                    self?.performLogin(uid: uid)
                }
            )
        } else {
            performLogin(uid: uid)
        }
    }

    private func performLogin(uid: String) {
        CometChat.login(
            UID: uid,
            apiKey: authKey,
            onSuccess: { [weak self] user in
                print("Login success: \(user.uid ?? "")")

                DispatchQueue.main.async {
                    let chatsVC = ChatsViewController()

                    if let nav = self?.navigationController {
                        nav.setViewControllers([chatsVC], animated: true)
                    } else {
                        let nav = UINavigationController(rootViewController: chatsVC)
                        nav.modalPresentationStyle = .fullScreen
                        self?.present(nav, animated: true)
                    }
                }
            },
            onError: { error in
                print("Login failed: \(error.errorDescription)")
            }
        )
    }

}

