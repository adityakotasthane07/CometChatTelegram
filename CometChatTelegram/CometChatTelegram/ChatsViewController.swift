//
//  UsersListViewController.swift
//  CometChatTelegram
//
//  Shows list of users from your CometChat app so you can start chats.
//

import UIKit
import CometChatSDK

class ChatsViewController: UIViewController, UITableViewDataSource, UITableViewDelegate {

    private let tableView = UITableView()
    private var conversations: [Conversation] = []
    private var conversationRequest: ConversationRequest?
    
    // Empty state view
    private let emptyStateView = UIView()
    private let emptyStateLabel = UILabel()

    // MARK: - Lifecycle

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Chats"
        view.backgroundColor = .systemBackground

        setupTableView()
        setupNavigationBar()
        setupEmptyState()
        fetchConversations()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        // Refresh when coming back from MainChatViewController to show updated last messages
        fetchConversations()
    }

    // MARK: - UI Setup

    private func setupNavigationBar() {
        // New Chat button (right side)
        let newChatButton = UIBarButtonItem(
            barButtonSystemItem: .add,
            target: self,
            action: #selector(newChatTapped)
        )
        navigationItem.rightBarButtonItem = newChatButton
        
        // Logout button (left top) with CometChat primary color
        let logoutButton = UIBarButtonItem(
            title: "Logout",
            style: .plain,
            target: self,
            action: #selector(logoutButtonTapped)
        )
        logoutButton.tintColor = .systemIndigo
        navigationItem.leftBarButtonItem = logoutButton
    }

    private func setupTableView() {
        tableView.translatesAutoresizingMaskIntoConstraints = false
        tableView.dataSource = self
        tableView.delegate = self
        tableView.rowHeight = 72
        tableView.separatorInset = UIEdgeInsets(top: 0, left: 72, bottom: 0, right: 0)

        tableView.register(
            ChatListCellTableViewCell.self,
            forCellReuseIdentifier: ChatListCellTableViewCell.identifier
        )

        view.addSubview(tableView)

        NSLayoutConstraint.activate([
            tableView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
    }
    
    private func setupEmptyState() {
        emptyStateView.translatesAutoresizingMaskIntoConstraints = false
        emptyStateView.backgroundColor = .systemBackground
        emptyStateView.isHidden = true
        
        emptyStateLabel.translatesAutoresizingMaskIntoConstraints = false
        emptyStateLabel.text = "Start the conversation"
        emptyStateLabel.font = .systemFont(ofSize: 16)
        emptyStateLabel.textColor = .secondaryLabel
        emptyStateLabel.textAlignment = .center
        emptyStateLabel.numberOfLines = 0
        
        emptyStateView.addSubview(emptyStateLabel)
        view.addSubview(emptyStateView)
        
        NSLayoutConstraint.activate([
            emptyStateView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            emptyStateView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            emptyStateView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            emptyStateView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            
            emptyStateLabel.centerXAnchor.constraint(equalTo: emptyStateView.centerXAnchor),
            emptyStateLabel.centerYAnchor.constraint(equalTo: emptyStateView.centerYAnchor),
            emptyStateLabel.leadingAnchor.constraint(greaterThanOrEqualTo: emptyStateView.leadingAnchor, constant: 32),
            emptyStateLabel.trailingAnchor.constraint(lessThanOrEqualTo: emptyStateView.trailingAnchor, constant: -32)
        ])
    }
    
    private func updateEmptyStateVisibility() {
        // Show empty state only if there are no conversations at all
        // (We show all conversations, even if their last message is deleted - the cell will show "Start the conversation")
        emptyStateView.isHidden = conversations.count > 0
        tableView.isHidden = conversations.count == 0
    }

    // MARK: - Data

    private func fetchConversations() {
        let builder = ConversationRequest.ConversationRequestBuilder(limit: 50)
        conversationRequest = builder.build()

        conversationRequest?.fetchNext(
            onSuccess: { [weak self] conversations in
                DispatchQueue.main.async {
                    guard let self = self else { return }
                    self.conversations = conversations
                    self.tableView.reloadData()
                    self.updateEmptyStateVisibility()
                }
            },
            onError: { error in
                print("Conversation fetch failed: \(error?.errorDescription ?? "")")
            }
        )
    }

    // MARK: - Actions

    @objc private func newChatTapped() {
        let vc = NewChatViewController()
        navigationController?.pushViewController(vc, animated: true)
    }
    
    @objc private func logoutButtonTapped() {
        showLogoutConfirmation()
    }
    
    private func showLogoutConfirmation() {
        let alert = UIAlertController(
            title: "Logout",
            message: "Do you want to logout?",
            preferredStyle: .alert
        )
        
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        alert.addAction(UIAlertAction(title: "Logout", style: .destructive) { [weak self] _ in
            self?.performLogout()
        })
        
        present(alert, animated: true)
    }
    
    private func performLogout() {
        // Animate logout - fade and scale down
        UIView.animate(withDuration: 0.3, animations: {
            self.view.alpha = 0
            self.view.transform = CGAffineTransform(scaleX: 0.95, y: 0.95)
        }) { [weak self] _ in
            self?.executeLogout()
        }
    }
    
    private func executeLogout() {
        CometChat.logout(
            onSuccess: { [weak self] _ in
                print("Logout success")
                DispatchQueue.main.async {
                    self?.navigateToLogin()
                }
            },
            onError: { [weak self] error in
                print("Logout failed: \(error.errorDescription)")
                DispatchQueue.main.async {
                    // Even if logout fails, navigate to login
                    self?.navigateToLogin()
                }
            }
        )
    }
    
    private func navigateToLogin() {
        // Find the window to ensure we can set the root view controller
        guard let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
              let window = windowScene.windows.first else {
            return
        }
        
        // Create a fresh login screen
        let loginVC = ViewController()
        let nav = UINavigationController(rootViewController: loginVC)
        nav.modalPresentationStyle = .fullScreen
        
        // Dismiss this view controller's modal presentation (the navigation controller)
        // Then set the window's root to the login screen
        dismiss(animated: false) {
            // After dismissal, set the new root with animation
            DispatchQueue.main.async {
                UIView.transition(with: window, duration: 0.3, options: .transitionCrossDissolve, animations: {
                    window.rootViewController = nav
                }, completion: nil)
            }
        }
    }

    // MARK: - UITableViewDataSource

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return conversations.count
    }

    func tableView(
        _ tableView: UITableView,
        cellForRowAt indexPath: IndexPath
    ) -> UITableViewCell {

        let cell = tableView.dequeueReusableCell(
            withIdentifier: ChatListCellTableViewCell.identifier,
            for: indexPath
        ) as! ChatListCellTableViewCell

        let conversation = conversations[indexPath.row]
        cell.configure(with: conversation)
        return cell
    }

    // MARK: - UITableViewDelegate

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)

        let conversation = conversations[indexPath.row]

        // Handle user chat
        if let user = conversation.conversationWith as? User,
           let uid = user.uid,
           let name = user.name {
            let chatVC = MainChatViewController(
                receiverUid: uid,
                receiverName: name
            )
            navigationController?.pushViewController(chatVC, animated: true)
        }
        // Handle group chat
        else if let group = conversation.conversationWith as? Group,
                !group.guid.isEmpty,
                let name = group.name {
            let chatVC = MainChatViewController(
                receiverGuid: group.guid,
                receiverName: name
            )
            navigationController?.pushViewController(chatVC, animated: true)
        }
    }
}
