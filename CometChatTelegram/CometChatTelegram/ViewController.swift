//
//  ViewController.swift
//  CometChatTelegram
//
//  Created by Aditya on 05/01/26.
//

import UIKit
import CometChatSDK

class ViewController: UIViewController {
    
    // MARK: - Constants
    private let authKey = "8d4b06da88919f92744057c36f7f29335f262371"
    private let primaryColor = UIColor.systemIndigo
    
    // MARK: - UI Components
    private let scrollView = UIScrollView()
    private let contentView = UIView()
    
    private let logoImageView = UIImageView()
    private let titleLabel = UILabel()
    private let subtitleLabel = UILabel()
    
    private let uidTextField = UITextField()
    private let loginButton = UIButton(type: .system)
    private let signupButton = UIButton(type: .system)
    
    private let loadingIndicator = UIActivityIndicatorView(style: .medium)
    
    // MARK: - State
    private var isLoggingIn = false
    
    // MARK: - Lifecycle
    
    override func viewDidLoad() {
        super.viewDidLoad()
        setupUI()
        setupConstraints()
    }
    
    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        resetUIState()
    }
    
    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        animateEntry()
    }
    
    // MARK: - UI Setup
    
    private func setupUI() {
        view.backgroundColor = .systemBackground
        
        // ScrollView
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.showsVerticalScrollIndicator = false
        view.addSubview(scrollView)
        
        contentView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.addSubview(contentView)
        
        // Logo
        logoImageView.translatesAutoresizingMaskIntoConstraints = false
        logoImageView.image = UIImage(systemName: "message.fill")
        logoImageView.tintColor = primaryColor
        logoImageView.contentMode = .scaleAspectFit
        logoImageView.alpha = 0
        logoImageView.transform = CGAffineTransform(scaleX: 0.5, y: 0.5)
        contentView.addSubview(logoImageView)
        
        // Title
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        titleLabel.text = "CometChat"
        titleLabel.font = .systemFont(ofSize: 32, weight: .bold)
        titleLabel.textColor = .label
        titleLabel.textAlignment = .center
        titleLabel.alpha = 0
        titleLabel.transform = CGAffineTransform(translationX: 0, y: 20)
        contentView.addSubview(titleLabel)
        
        // Subtitle
        subtitleLabel.translatesAutoresizingMaskIntoConstraints = false
        subtitleLabel.text = "Connect with your friends"
        subtitleLabel.font = .systemFont(ofSize: 16, weight: .regular)
        subtitleLabel.textColor = .secondaryLabel
        subtitleLabel.textAlignment = .center
        subtitleLabel.alpha = 0
        subtitleLabel.transform = CGAffineTransform(translationX: 0, y: 20)
        contentView.addSubview(subtitleLabel)
        
        // UID TextField
        uidTextField.translatesAutoresizingMaskIntoConstraints = false
        uidTextField.placeholder = "Enter your UID"
        uidTextField.borderStyle = .roundedRect
        uidTextField.autocapitalizationType = .none
        uidTextField.autocorrectionType = .no
        uidTextField.keyboardType = .default
        uidTextField.returnKeyType = .go
        uidTextField.delegate = self
        uidTextField.alpha = 0
        uidTextField.transform = CGAffineTransform(translationX: 0, y: 30)
        contentView.addSubview(uidTextField)
        
        // Login Button
        loginButton.translatesAutoresizingMaskIntoConstraints = false
        loginButton.setTitle("Login", for: .normal)
        loginButton.titleLabel?.font = .systemFont(ofSize: 17, weight: .semibold)
        loginButton.setTitleColor(.white, for: .normal)
        loginButton.backgroundColor = primaryColor
        loginButton.layer.cornerRadius = 12
        loginButton.addTarget(self, action: #selector(loginButtonTapped), for: .touchUpInside)
        loginButton.alpha = 0
        loginButton.transform = CGAffineTransform(translationX: 0, y: 30)
        contentView.addSubview(loginButton)
        
        // Loading Indicator
        loadingIndicator.translatesAutoresizingMaskIntoConstraints = false
        loadingIndicator.color = .white
        loadingIndicator.hidesWhenStopped = true
        loginButton.addSubview(loadingIndicator)
        
        // Signup Button
        signupButton.translatesAutoresizingMaskIntoConstraints = false
        signupButton.setTitle("Don't have an account? Sign up", for: .normal)
        signupButton.titleLabel?.font = .systemFont(ofSize: 15, weight: .regular)
        signupButton.setTitleColor(primaryColor, for: .normal)
        signupButton.addTarget(self, action: #selector(signupButtonTapped), for: .touchUpInside)
        signupButton.alpha = 0
        signupButton.transform = CGAffineTransform(translationX: 0, y: 30)
        contentView.addSubview(signupButton)
    }
    
    private func setupConstraints() {
        NSLayoutConstraint.activate([
            // ScrollView
            scrollView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            
            // ContentView
            contentView.topAnchor.constraint(equalTo: scrollView.topAnchor),
            contentView.leadingAnchor.constraint(equalTo: scrollView.leadingAnchor),
            contentView.trailingAnchor.constraint(equalTo: scrollView.trailingAnchor),
            contentView.bottomAnchor.constraint(equalTo: scrollView.bottomAnchor),
            contentView.widthAnchor.constraint(equalTo: scrollView.widthAnchor),
            
            // Logo
            logoImageView.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 60),
            logoImageView.centerXAnchor.constraint(equalTo: contentView.centerXAnchor),
            logoImageView.widthAnchor.constraint(equalToConstant: 80),
            logoImageView.heightAnchor.constraint(equalToConstant: 80),
            
            // Title
            titleLabel.topAnchor.constraint(equalTo: logoImageView.bottomAnchor, constant: 24),
            titleLabel.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 32),
            titleLabel.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -32),
            
            // Subtitle
            subtitleLabel.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 8),
            subtitleLabel.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 32),
            subtitleLabel.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -32),
            
            // UID TextField
            uidTextField.topAnchor.constraint(equalTo: subtitleLabel.bottomAnchor, constant: 48),
            uidTextField.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 32),
            uidTextField.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -32),
            uidTextField.heightAnchor.constraint(equalToConstant: 50),
            
            // Login Button
            loginButton.topAnchor.constraint(equalTo: uidTextField.bottomAnchor, constant: 24),
            loginButton.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 32),
            loginButton.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -32),
            loginButton.heightAnchor.constraint(equalToConstant: 50),
            
            // Loading Indicator
            loadingIndicator.centerXAnchor.constraint(equalTo: loginButton.centerXAnchor),
            loadingIndicator.centerYAnchor.constraint(equalTo: loginButton.centerYAnchor),
            
            // Signup Button
            signupButton.topAnchor.constraint(equalTo: loginButton.bottomAnchor, constant: 24),
            signupButton.centerXAnchor.constraint(equalTo: contentView.centerXAnchor),
            signupButton.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -32)
        ])
    }
    
    func resetUIState() {
        uidTextField.text = ""
        uidTextField.resignFirstResponder()
        isLoggingIn = false
        updateLoginButtonState()
        
        // Reset animations for re-entry
        logoImageView.alpha = 0
        logoImageView.transform = CGAffineTransform(scaleX: 0.5, y: 0.5)
        titleLabel.alpha = 0
        titleLabel.transform = CGAffineTransform(translationX: 0, y: 20)
        subtitleLabel.alpha = 0
        subtitleLabel.transform = CGAffineTransform(translationX: 0, y: 20)
        uidTextField.alpha = 0
        uidTextField.transform = CGAffineTransform(translationX: 0, y: 30)
        loginButton.alpha = 0
        loginButton.transform = CGAffineTransform(translationX: 0, y: 30)
        signupButton.alpha = 0
        signupButton.transform = CGAffineTransform(translationX: 0, y: 30)
        
        // Re-animate entry
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            self.animateEntry()
        }
    }
    
    // MARK: - Animations
    
    private func animateEntry() {
        // Logo animation
        UIView.animate(withDuration: 0.6, delay: 0, usingSpringWithDamping: 0.7, initialSpringVelocity: 0.5, options: .curveEaseOut) {
            self.logoImageView.alpha = 1
            self.logoImageView.transform = .identity
        }
        
        // Title animation
        UIView.animate(withDuration: 0.5, delay: 0.2, options: .curveEaseOut) {
            self.titleLabel.alpha = 1
            self.titleLabel.transform = .identity
        }
        
        // Subtitle animation
        UIView.animate(withDuration: 0.5, delay: 0.3, options: .curveEaseOut) {
            self.subtitleLabel.alpha = 1
            self.subtitleLabel.transform = .identity
        }
        
        // TextField animation
        UIView.animate(withDuration: 0.5, delay: 0.4, options: .curveEaseOut) {
            self.uidTextField.alpha = 1
            self.uidTextField.transform = .identity
        }
        
        // Button animations
        UIView.animate(withDuration: 0.5, delay: 0.5, options: .curveEaseOut) {
            self.loginButton.alpha = 1
            self.loginButton.transform = .identity
        }
        
        UIView.animate(withDuration: 0.5, delay: 0.6, options: .curveEaseOut) {
            self.signupButton.alpha = 1
            self.signupButton.transform = .identity
        }
    }
    
    private func shakeTextField() {
        let animation = CAKeyframeAnimation(keyPath: "transform.translation.x")
        animation.timingFunction = CAMediaTimingFunction(name: .linear)
        animation.duration = 0.5
        animation.values = [-10, 10, -10, 10, -5, 5, -2.5, 2.5, 0]
        uidTextField.layer.add(animation, forKey: "shake")
    }
    
    private func animateButtonPress(_ button: UIButton, completion: @escaping () -> Void) {
        UIView.animate(withDuration: 0.1, animations: {
            button.transform = CGAffineTransform(scaleX: 0.95, y: 0.95)
        }) { _ in
            UIView.animate(withDuration: 0.1, animations: {
                button.transform = .identity
            }) { _ in
                completion()
            }
        }
    }
    
    // MARK: - Actions
    
    @objc private func loginButtonTapped() {
        guard !isLoggingIn else { return }
        
        animateButtonPress(loginButton) { [weak self] in
            self?.performLogin()
        }
    }
    
    @objc private func signupButtonTapped() {
        animateButtonPress(signupButton) { [weak self] in
            self?.navigateToSignup()
        }
    }
    
    private func navigateToSignup() {
        let signupVC = SignupViewController()
        signupVC.modalPresentationStyle = .fullScreen
        signupVC.modalTransitionStyle = .coverVertical
        present(signupVC, animated: true)
    }
    
    // MARK: - Login Logic
    
    private func performLogin() {
        guard let uid = uidTextField.text?.trimmingCharacters(in: .whitespacesAndNewlines),
              !uid.isEmpty else {
            shakeTextField()
            showError("Please enter your UID")
            return
        }
        
        isLoggingIn = true
        updateLoginButtonState()
        uidTextField.resignFirstResponder()
        
        // Clear any previous session
        if CometChat.getLoggedInUser() != nil {
            CometChat.logout(
                onSuccess: { [weak self] _ in
                    self?.executeLogin(uid: uid)
                },
                onError: { [weak self] _ in
                    // Even if logout fails, try login again
                    self?.executeLogin(uid: uid)
                }
            )
        } else {
            executeLogin(uid: uid)
        }
    }
    
    private func executeLogin(uid: String) {
        CometChat.login(
            UID: uid,
            apiKey: authKey,
            onSuccess: { [weak self] user in
                print("Login success: \(user.uid ?? "")")
                DispatchQueue.main.async {
                    self?.handleLoginSuccess()
                }
            },
            onError: { [weak self] error in
                print("Login failed: \(error.errorDescription)")
                DispatchQueue.main.async {
                    self?.handleLoginError(error.errorDescription)
                }
            }
        )
    }
    
    private func handleLoginSuccess() {
        let chatsVC = ChatsViewController()
        let nav = UINavigationController(rootViewController: chatsVC)
        nav.modalPresentationStyle = .fullScreen
        
        // Animate transition
        UIView.animate(withDuration: 0.3, animations: {
            self.view.alpha = 0
            self.view.transform = CGAffineTransform(scaleX: 0.95, y: 0.95)
        }) { _ in
            self.present(nav, animated: false)
        }
    }
    
    private func handleLoginError(_ errorMessage: String) {
        isLoggingIn = false
        updateLoginButtonState()
        shakeTextField()
        showError(errorMessage)
    }
    
    private func updateLoginButtonState() {
        if isLoggingIn {
            loginButton.isEnabled = false
            loginButton.setTitle("", for: .normal)
            loadingIndicator.startAnimating()
            loginButton.alpha = 0.7
        } else {
            loginButton.isEnabled = true
            loginButton.setTitle("Login", for: .normal)
            loadingIndicator.stopAnimating()
            loginButton.alpha = 1.0
        }
    }
    
    private func showError(_ message: String) {
        let alert = UIAlertController(title: "Error", message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default))
        present(alert, animated: true)
    }
}

// MARK: - UITextFieldDelegate

extension ViewController: UITextFieldDelegate {
    func textFieldShouldReturn(_ textField: UITextField) -> Bool {
        if textField == uidTextField {
            loginButtonTapped()
        }
        return true
    }
}
