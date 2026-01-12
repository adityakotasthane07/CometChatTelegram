//
//  SignupViewController.swift
//  CometChatTelegram
//
//  Created by Aditya on 05/01/26.
//

import UIKit
import CometChatSDK

class SignupViewController: UIViewController {
    
    // MARK: - Constants
    private let authKey = "8d4b06da88919f92744057c36f7f29335f262371"
    
    // Gradient colors matching the logo
    private let gradientColors: [UIColor] = [
        UIColor(red: 0.0, green: 0.8, blue: 1.0, alpha: 1.0), // Cyan
        UIColor(red: 0.5, green: 0.0, blue: 1.0, alpha: 1.0), // Purple
        UIColor(red: 1.0, green: 0.0, blue: 0.5, alpha: 1.0), // Magenta
        UIColor(red: 1.0, green: 0.3, blue: 0.0, alpha: 1.0)  // Orange-Red
    ]
    
    // MARK: - UI Components
    private let scrollView = UIScrollView()
    private let contentView = UIView()
    
    private let logoImageView = UIImageView()
    private let subtitleLabel = UILabel()
    
    private let uidTextField = UITextField()
    private let nameTextField = UITextField()
    private let emailTextField = UITextField()
    
    private let doneButton = UIButton(type: .system)
    private let backButton = UIButton(type: .system)
    private let gradientLayer = CAGradientLayer()
    
    private let loadingIndicator = UIActivityIndicatorView(style: .medium)
    
    // MARK: - State
    private var isSigningUp = false
    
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
        updateGradientFrame()
    }
    
    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        updateGradientFrame()
    }
    
    private func updateGradientFrame() {
        gradientLayer.frame = doneButton.bounds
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
        
        // Back Button
        backButton.translatesAutoresizingMaskIntoConstraints = false
        backButton.setImage(UIImage(systemName: "chevron.left"), for: .normal)
        backButton.tintColor = gradientColors[1] // Purple color
        backButton.addTarget(self, action: #selector(backButtonTapped), for: .touchUpInside)
        view.addSubview(backButton)
        
        // Logo - bigger size
        logoImageView.translatesAutoresizingMaskIntoConstraints = false
        logoImageView.image = UIImage(named: "appLogo")
        logoImageView.contentMode = .scaleAspectFit
        logoImageView.alpha = 0
        logoImageView.transform = CGAffineTransform(scaleX: 0.5, y: 0.5)
        contentView.addSubview(logoImageView)
        
        // Subtitle
        subtitleLabel.translatesAutoresizingMaskIntoConstraints = false
        subtitleLabel.text = "Connect with your friends"
        subtitleLabel.font = .systemFont(ofSize: 18, weight: .medium)
        subtitleLabel.textColor = UIColor(red: 0.4, green: 0.4, blue: 0.4, alpha: 1.0)
        subtitleLabel.textAlignment = .center
        subtitleLabel.alpha = 0
        subtitleLabel.transform = CGAffineTransform(translationX: 0, y: 20)
        contentView.addSubview(subtitleLabel)
        
        // UID TextField - styled to match logo
        uidTextField.translatesAutoresizingMaskIntoConstraints = false
        uidTextField.placeholder = "UID (required)"
        uidTextField.borderStyle = .none
        uidTextField.backgroundColor = UIColor.systemGray6
        uidTextField.layer.cornerRadius = 14
        uidTextField.layer.borderWidth = 1.5
        uidTextField.layer.borderColor = UIColor.systemGray4.cgColor
        uidTextField.autocapitalizationType = .none
        uidTextField.autocorrectionType = .no
        uidTextField.keyboardType = .default
        uidTextField.returnKeyType = .next
        uidTextField.delegate = self
        uidTextField.tag = 0
        uidTextField.leftView = UIView(frame: CGRect(x: 0, y: 0, width: 16, height: 50))
        uidTextField.leftViewMode = .always
        uidTextField.rightView = UIView(frame: CGRect(x: 0, y: 0, width: 16, height: 50))
        uidTextField.rightViewMode = .always
        uidTextField.alpha = 0
        uidTextField.transform = CGAffineTransform(translationX: 0, y: 30)
        contentView.addSubview(uidTextField)
        
        // Name TextField
        nameTextField.translatesAutoresizingMaskIntoConstraints = false
        nameTextField.placeholder = "Name (required)"
        nameTextField.borderStyle = .none
        nameTextField.backgroundColor = UIColor.systemGray6
        nameTextField.layer.cornerRadius = 14
        nameTextField.layer.borderWidth = 1.5
        nameTextField.layer.borderColor = UIColor.systemGray4.cgColor
        nameTextField.autocapitalizationType = .words
        nameTextField.autocorrectionType = .no
        nameTextField.keyboardType = .default
        nameTextField.returnKeyType = .next
        nameTextField.delegate = self
        nameTextField.tag = 1
        nameTextField.leftView = UIView(frame: CGRect(x: 0, y: 0, width: 16, height: 50))
        nameTextField.leftViewMode = .always
        nameTextField.rightView = UIView(frame: CGRect(x: 0, y: 0, width: 16, height: 50))
        nameTextField.rightViewMode = .always
        nameTextField.alpha = 0
        nameTextField.transform = CGAffineTransform(translationX: 0, y: 30)
        contentView.addSubview(nameTextField)
        
        // Email TextField
        emailTextField.translatesAutoresizingMaskIntoConstraints = false
        emailTextField.placeholder = "Email (optional)"
        emailTextField.borderStyle = .none
        emailTextField.backgroundColor = UIColor.systemGray6
        emailTextField.layer.cornerRadius = 14
        emailTextField.layer.borderWidth = 1.5
        emailTextField.layer.borderColor = UIColor.systemGray4.cgColor
        emailTextField.autocapitalizationType = .none
        emailTextField.autocorrectionType = .no
        emailTextField.keyboardType = .emailAddress
        emailTextField.returnKeyType = .go
        emailTextField.delegate = self
        emailTextField.tag = 2
        emailTextField.leftView = UIView(frame: CGRect(x: 0, y: 0, width: 16, height: 50))
        emailTextField.leftViewMode = .always
        emailTextField.rightView = UIView(frame: CGRect(x: 0, y: 0, width: 16, height: 50))
        emailTextField.rightViewMode = .always
        emailTextField.alpha = 0
        emailTextField.transform = CGAffineTransform(translationX: 0, y: 30)
        contentView.addSubview(emailTextField)
        
        // Done Button - gradient background
        doneButton.translatesAutoresizingMaskIntoConstraints = false
        doneButton.setTitle("Create Account", for: .normal)
        doneButton.titleLabel?.font = .systemFont(ofSize: 17, weight: .semibold)
        doneButton.setTitleColor(.white, for: .normal)
        doneButton.layer.cornerRadius = 14
        doneButton.clipsToBounds = true
        doneButton.addTarget(self, action: #selector(doneButtonTapped), for: .touchUpInside)
        doneButton.alpha = 0
        doneButton.transform = CGAffineTransform(translationX: 0, y: 30)
        contentView.addSubview(doneButton)
        
        // Setup gradient for button
        gradientLayer.colors = gradientColors.map { $0.cgColor }
        gradientLayer.startPoint = CGPoint(x: 0, y: 0)
        gradientLayer.endPoint = CGPoint(x: 1, y: 0)
        gradientLayer.cornerRadius = 14
        doneButton.layer.insertSublayer(gradientLayer, at: 0)
        
        // Loading Indicator
        loadingIndicator.translatesAutoresizingMaskIntoConstraints = false
        loadingIndicator.color = .white
        loadingIndicator.hidesWhenStopped = true
        doneButton.addSubview(loadingIndicator)
    }
    
    private func setupConstraints() {
        NSLayoutConstraint.activate([
            // Back Button
            backButton.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 16),
            backButton.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            backButton.widthAnchor.constraint(equalToConstant: 44),
            backButton.heightAnchor.constraint(equalToConstant: 44),
            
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
            
            // Logo - bigger size
            logoImageView.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 40),
            logoImageView.centerXAnchor.constraint(equalTo: contentView.centerXAnchor),
            logoImageView.widthAnchor.constraint(equalToConstant: 120),
            logoImageView.heightAnchor.constraint(equalToConstant: 120),
            
            // Subtitle
            subtitleLabel.topAnchor.constraint(equalTo: logoImageView.bottomAnchor, constant: 20),
            subtitleLabel.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 32),
            subtitleLabel.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -32),
            
            // UID TextField
            uidTextField.topAnchor.constraint(equalTo: subtitleLabel.bottomAnchor, constant: 40),
            uidTextField.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 32),
            uidTextField.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -32),
            uidTextField.heightAnchor.constraint(equalToConstant: 50),
            
            // Name TextField
            nameTextField.topAnchor.constraint(equalTo: uidTextField.bottomAnchor, constant: 16),
            nameTextField.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 32),
            nameTextField.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -32),
            nameTextField.heightAnchor.constraint(equalToConstant: 50),
            
            // Email TextField
            emailTextField.topAnchor.constraint(equalTo: nameTextField.bottomAnchor, constant: 16),
            emailTextField.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 32),
            emailTextField.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -32),
            emailTextField.heightAnchor.constraint(equalToConstant: 50),
            
            // Done Button
            doneButton.topAnchor.constraint(equalTo: emailTextField.bottomAnchor, constant: 24),
            doneButton.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 32),
            doneButton.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -32),
            doneButton.heightAnchor.constraint(equalToConstant: 50),
            doneButton.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -32),
            
            // Loading Indicator
            loadingIndicator.centerXAnchor.constraint(equalTo: doneButton.centerXAnchor),
            loadingIndicator.centerYAnchor.constraint(equalTo: doneButton.centerYAnchor)
        ])
    }
    
    private func resetUIState() {
        uidTextField.text = ""
        nameTextField.text = ""
        emailTextField.text = ""
        uidTextField.resignFirstResponder()
        nameTextField.resignFirstResponder()
        emailTextField.resignFirstResponder()
        isSigningUp = false
        updateDoneButtonState()
    }
    
    // MARK: - Animations
    
    private func animateEntry() {
        // Logo animation
        UIView.animate(withDuration: 0.6, delay: 0, usingSpringWithDamping: 0.7, initialSpringVelocity: 0.5, options: .curveEaseOut) {
            self.logoImageView.alpha = 1
            self.logoImageView.transform = .identity
        }
        
        // Subtitle animation
        UIView.animate(withDuration: 0.5, delay: 0.2, options: .curveEaseOut) {
            self.subtitleLabel.alpha = 1
            self.subtitleLabel.transform = .identity
        }
        
        // TextField animations with stagger
        UIView.animate(withDuration: 0.5, delay: 0.3, options: .curveEaseOut) {
            self.uidTextField.alpha = 1
            self.uidTextField.transform = .identity
        }
        
        UIView.animate(withDuration: 0.5, delay: 0.4, options: .curveEaseOut) {
            self.nameTextField.alpha = 1
            self.nameTextField.transform = .identity
        }
        
        UIView.animate(withDuration: 0.5, delay: 0.5, options: .curveEaseOut) {
            self.emailTextField.alpha = 1
            self.emailTextField.transform = .identity
        }
        
        // Button animation
        UIView.animate(withDuration: 0.5, delay: 0.6, options: .curveEaseOut) {
            self.doneButton.alpha = 1
            self.doneButton.transform = .identity
        }
    }
    
    private func shakeTextField(_ textField: UITextField) {
        let animation = CAKeyframeAnimation(keyPath: "transform.translation.x")
        animation.timingFunction = CAMediaTimingFunction(name: .linear)
        animation.duration = 0.5
        animation.values = [-10, 10, -10, 10, -5, 5, -2.5, 2.5, 0]
        textField.layer.add(animation, forKey: "shake")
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
    
    @objc private func backButtonTapped() {
        dismiss(animated: true)
    }
    
    @objc private func doneButtonTapped() {
        guard !isSigningUp else { return }
        
        animateButtonPress(doneButton) { [weak self] in
            self?.performSignup()
        }
    }
    
    // MARK: - Signup Logic
    
    private func performSignup() {
        guard let uid = uidTextField.text?.trimmingCharacters(in: .whitespacesAndNewlines),
              !uid.isEmpty else {
            shakeTextField(uidTextField)
            showError("UID is required")
            return
        }
        
        guard let name = nameTextField.text?.trimmingCharacters(in: .whitespacesAndNewlines),
              !name.isEmpty else {
            shakeTextField(nameTextField)
            showError("Name is required")
            return
        }
        
        let email = emailTextField.text?.trimmingCharacters(in: .whitespacesAndNewlines)
        
        isSigningUp = true
        updateDoneButtonState()
        view.endEditing(true)
        
        // Create user object
        let user = User(uid: uid, name: name)
        
        // Create user in CometChat
        CometChat.createUser(
            user: user,
            apiKey: authKey,
            onSuccess: { [weak self] createdUser in
                print("User created successfully: \(createdUser.uid ?? "")")
                DispatchQueue.main.async {
                    self?.handleSignupSuccess(uid: uid)
                }
            },
            onError: { [weak self] error in
                print("Signup failed: \(error?.errorDescription ?? "")")
                DispatchQueue.main.async {
                    self?.handleSignupError(error?.errorDescription ?? "Failed to create account")
                }
            }
        )
    }
    
    private func handleSignupSuccess(uid: String) {
        // After creating user, automatically log them in
        CometChat.login(
            UID: uid,
            apiKey: authKey,
            onSuccess: { [weak self] user in
                print("Auto-login after signup success: \(user.uid ?? "")")
                DispatchQueue.main.async {
                    self?.navigateToChats()
                }
            },
            onError: { [weak self] error in
                print("Auto-login after signup failed: \(error.errorDescription)")
                DispatchQueue.main.async {
                    // Show success but ask user to login manually
                    self?.showSuccessMessage()
                }
            }
        )
    }
    
    private func navigateToChats() {
        let chatsVC = ChatsViewController()
        let nav = UINavigationController(rootViewController: chatsVC)
        nav.modalPresentationStyle = .fullScreen
        
        // Animate transition - dismiss signup and present chats
        UIView.animate(withDuration: 0.3, animations: {
            self.view.alpha = 0
            self.view.transform = CGAffineTransform(scaleX: 0.95, y: 0.95)
        }) { _ in
            // Dismiss signup screen first, then present chats
            self.dismiss(animated: false) {
                // Present chats from the login screen (which is the presenting view controller)
                if let presentingVC = self.presentingViewController {
                    presentingVC.present(nav, animated: false)
                } else {
                    // Fallback: find window and set root
                    if let windowScene = self.view.window?.windowScene,
                       let window = windowScene.windows.first {
                        UIView.transition(with: window, duration: 0.3, options: .transitionCrossDissolve, animations: {
                            window.rootViewController = nav
                        }, completion: nil)
                    }
                }
            }
        }
    }
    
    private func handleSignupError(_ errorMessage: String) {
        isSigningUp = false
        updateDoneButtonState()
        showError(errorMessage)
    }
    
    private func showSuccessMessage() {
        let alert = UIAlertController(
            title: "Account Created",
            message: "Your account has been created successfully. Please login to continue.",
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: "OK", style: .default) { [weak self] _ in
            self?.dismiss(animated: true)
        })
        present(alert, animated: true)
    }
    
    private func updateDoneButtonState() {
        if isSigningUp {
            doneButton.isEnabled = false
            doneButton.setTitle("", for: .normal)
            loadingIndicator.startAnimating()
            doneButton.alpha = 0.7
        } else {
            doneButton.isEnabled = true
            doneButton.setTitle("Create Account", for: .normal)
            loadingIndicator.stopAnimating()
            doneButton.alpha = 1.0
        }
    }
    
    private func showError(_ message: String) {
        let alert = UIAlertController(title: "Error", message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default))
        present(alert, animated: true)
    }
}

// MARK: - UITextFieldDelegate

extension SignupViewController: UITextFieldDelegate {
    func textFieldShouldReturn(_ textField: UITextField) -> Bool {
        if textField == uidTextField {
            nameTextField.becomeFirstResponder()
        } else if textField == nameTextField {
            emailTextField.becomeFirstResponder()
        } else if textField == emailTextField {
            doneButtonTapped()
        }
        return true
    }
}
