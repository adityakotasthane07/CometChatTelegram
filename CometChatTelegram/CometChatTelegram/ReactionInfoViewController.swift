//
//  ReactionInfoViewController.swift
//  CometChatTelegram
//
//  Instagram-style reaction info view showing who reacted with what
//

import UIKit
import CometChatSDK

class ReactionInfoViewController: UIViewController {
    
    // MARK: - UI Components
    private let containerView = UIView()
    private let titleLabel = UILabel()
    private let tableView = UITableView()
    private let closeButton = UIButton(type: .system)
    private var containerHeightConstraint: NSLayoutConstraint!
    
    // MARK: - Data
    private var reactionItems: [(emoji: String, user: User, reaction: Reaction)] = [] // Flat list of all reactions
    private let message: BaseMessage
    var onReactionRemoved: ((BaseMessage) -> Void)? // Callback when reaction is removed
    
    // MARK: - Initialization
    
    init(message: BaseMessage) {
        self.message = message
        super.init(nibName: nil, bundle: nil)
        modalPresentationStyle = .overFullScreen
        modalTransitionStyle = .coverVertical
    }
    
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
    
    // MARK: - Lifecycle
    
    override func viewDidLoad() {
        super.viewDidLoad()
        setupUI()
        loadReactionData()
    }
    
    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        // Animate background fade-in smoothly
        UIView.animate(withDuration: 0.25) {
            self.view.backgroundColor = UIColor.black.withAlphaComponent(0.4)
        }
    }
    
    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        // Animate background fade-out smoothly
        UIView.animate(withDuration: 0.2) {
            self.view.backgroundColor = .clear
        }
    }
    
    // MARK: - UI Setup
    
    private func setupUI() {
        view.backgroundColor = .clear // Start transparent for smooth animation
        
        // Container view
        containerView.translatesAutoresizingMaskIntoConstraints = false
        containerView.backgroundColor = .systemBackground
        containerView.layer.cornerRadius = 20
        containerView.layer.maskedCorners = [.layerMinXMinYCorner, .layerMaxXMinYCorner]
        view.addSubview(containerView)
        
        // Title label
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        titleLabel.text = "Reactions"
        titleLabel.font = .systemFont(ofSize: 20, weight: .bold)
        titleLabel.textAlignment = .center
        containerView.addSubview(titleLabel)
        
        // Close button
        closeButton.translatesAutoresizingMaskIntoConstraints = false
        closeButton.setImage(UIImage(systemName: "xmark"), for: .normal)
        closeButton.tintColor = .label
        closeButton.addTarget(self, action: #selector(closeTapped), for: .touchUpInside)
        containerView.addSubview(closeButton)
        
        // Table view
        tableView.translatesAutoresizingMaskIntoConstraints = false
        tableView.delegate = self
        tableView.dataSource = self
        tableView.separatorStyle = .none
        tableView.register(ReactionInfoCell.self, forCellReuseIdentifier: "ReactionInfoCell")
        containerView.addSubview(tableView)
        
        // Container height constraint (will be updated dynamically)
        containerHeightConstraint = containerView.heightAnchor.constraint(equalToConstant: 400)
        containerHeightConstraint.priority = UILayoutPriority(999)
        
        NSLayoutConstraint.activate([
            // Container view - dynamic height, max 60% of screen
            containerView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            containerView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            containerView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            containerView.heightAnchor.constraint(lessThanOrEqualTo: view.heightAnchor, multiplier: 0.6),
            containerHeightConstraint,
            
            // Title label
            titleLabel.topAnchor.constraint(equalTo: containerView.safeAreaLayoutGuide.topAnchor, constant: 16),
            titleLabel.centerXAnchor.constraint(equalTo: containerView.centerXAnchor),
            
            // Close button
            closeButton.topAnchor.constraint(equalTo: containerView.safeAreaLayoutGuide.topAnchor, constant: 16),
            closeButton.trailingAnchor.constraint(equalTo: containerView.trailingAnchor, constant: -16),
            closeButton.widthAnchor.constraint(equalToConstant: 44),
            closeButton.heightAnchor.constraint(equalToConstant: 44),
            
            // Table view
            tableView.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 16),
            tableView.leadingAnchor.constraint(equalTo: containerView.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: containerView.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: containerView.bottomAnchor)
        ])
    }
    
    // MARK: - Data Loading
    
    private func loadReactionData() {
        // Fetch all reactions for this message (all emojis together)
        let builder = ReactionsRequestBuilder()
            .set(messageId: message.id)
            .set(limit: 10) // Fetch up to 10 reactions to avoid limit exceeded error
        
        let request = builder.build()
        
        // Fetch all reactions (which include user info and emoji)
        request.fetchNext(
            onSuccess: { [weak self] (reactions: [Reaction]) in
                // Create flat list: each user with their emoji
                var items: [(emoji: String, user: User, reaction: Reaction)] = []
                for reaction in reactions {
                    if let user = reaction.reactedBy {
                        items.append((
                            emoji: reaction.reaction,
                            user: user,
                            reaction: reaction
                        ))
                    }
                }
                
                // Sort by emoji, then by user name
                items.sort { first, second in
                    if first.emoji != second.emoji {
                        return first.emoji < second.emoji
                    }
                    return (first.user.name ?? first.user.uid ?? "") < (second.user.name ?? second.user.uid ?? "")
                }
                
                DispatchQueue.main.async {
                    self?.reactionItems = items
                    self?.tableView.reloadData()
                }
            },
            onError: { [weak self] (error: CometChatException?) in
                print("⚠️ Failed to fetch reactions: \(error?.errorDescription ?? "Unknown error")")
                DispatchQueue.main.async {
                    self?.reactionItems = []
                    self?.tableView.reloadData()
                }
            }
        )
    }
    
    // MARK: - Actions
    
    @objc private func closeTapped() {
        dismiss(animated: true)
    }
}

// MARK: - UITableViewDataSource & Delegate

extension ReactionInfoViewController: UITableViewDataSource, UITableViewDelegate {
    
    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return reactionItems.count
    }
    
    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "ReactionInfoCell", for: indexPath) as! ReactionInfoCell
        let item = reactionItems[indexPath.row]
        let currentUserId = CometChat.getLoggedInUser()?.uid
        let canDelete = item.user.uid == currentUserId // Only current user can delete their own reaction
        cell.configure(emoji: item.emoji, user: item.user, canDelete: canDelete)
        cell.onDeleteTapped = { [weak self] in
            self?.deleteReaction(item.reaction, emoji: item.emoji)
        }
        return cell
    }
    
    func tableView(_ tableView: UITableView, heightForRowAt indexPath: IndexPath) -> CGFloat {
        return 60 // Fixed height per user row
    }
    
    // MARK: - Delete Reaction
    
    private func deleteReaction(_ reaction: Reaction, emoji: String) {
        // Remove reaction using CometChat API
        CometChat.removeReaction(
            messageId: message.id,
            reaction: emoji,
            onSuccess: { [weak self] updatedMessage in
                print("✅ Reaction removed successfully")
                DispatchQueue.main.async {
                    // Remove from local list
                    self?.reactionItems.removeAll { $0.reaction.id == reaction.id }
                    self?.tableView.reloadData()
                    
                    // Notify parent to refresh
                    self?.onReactionRemoved?(updatedMessage)
                }
            },
            onError: { [weak self] error in
                print("❌ Failed to remove reaction: \(error?.errorDescription ?? "Unknown error")")
                DispatchQueue.main.async {
                    let alert = UIAlertController(
                        title: "Error",
                        message: "Failed to remove reaction: \(error?.errorDescription ?? "Unknown error")",
                        preferredStyle: .alert
                    )
                    alert.addAction(UIAlertAction(title: "OK", style: .default))
                    self?.present(alert, animated: true)
                }
            }
        )
    }
}

// MARK: - ReactionInfoCell

class ReactionInfoCell: UITableViewCell {
    
    private let emojiLabel = UILabel()
    private let nameLabel = UILabel()
    private let avatarImageView = UIImageView()
    private let deleteButton = UIButton(type: .system)
    private let mainStackView = UIStackView()
    private let avatarContainer = UIView()
    private let initialsLabel = UILabel()
    
    var onDeleteTapped: (() -> Void)?
    
    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        setupUI()
    }
    
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
    
    private func setupUI() {
        selectionStyle = .none
        
        // Main horizontal stack: emoji + avatar + name + delete button
        mainStackView.translatesAutoresizingMaskIntoConstraints = false
        mainStackView.axis = .horizontal
        mainStackView.spacing = 12
        mainStackView.alignment = .center
        contentView.addSubview(mainStackView)
        
        // Emoji label
        emojiLabel.translatesAutoresizingMaskIntoConstraints = false
        emojiLabel.font = .systemFont(ofSize: 24)
        emojiLabel.textAlignment = .center
        mainStackView.addArrangedSubview(emojiLabel)
        
        // Avatar container
        avatarContainer.translatesAutoresizingMaskIntoConstraints = false
        avatarContainer.backgroundColor = .systemGray5
        avatarContainer.layer.cornerRadius = 20
        avatarContainer.clipsToBounds = true
        mainStackView.addArrangedSubview(avatarContainer)
        
        // Avatar image view
        avatarImageView.translatesAutoresizingMaskIntoConstraints = false
        avatarImageView.contentMode = .scaleAspectFill
        avatarImageView.clipsToBounds = true
        avatarImageView.layer.cornerRadius = 20
        avatarImageView.backgroundColor = .systemGray5
        avatarContainer.addSubview(avatarImageView)
        
        // Initials label (fallback)
        initialsLabel.translatesAutoresizingMaskIntoConstraints = false
        initialsLabel.font = .systemFont(ofSize: 16, weight: .semibold)
        initialsLabel.textColor = .label
        initialsLabel.textAlignment = .center
        initialsLabel.backgroundColor = .systemGray4
        initialsLabel.layer.cornerRadius = 20
        initialsLabel.clipsToBounds = true
        avatarContainer.insertSubview(initialsLabel, at: 0)
        
        // Name label
        nameLabel.translatesAutoresizingMaskIntoConstraints = false
        nameLabel.font = .systemFont(ofSize: 16)
        nameLabel.textColor = .label
        nameLabel.numberOfLines = 1
        mainStackView.addArrangedSubview(nameLabel)
        
        // Delete button (only visible for current user's reactions)
        deleteButton.translatesAutoresizingMaskIntoConstraints = false
        deleteButton.setImage(UIImage(systemName: "xmark.circle.fill"), for: .normal)
        deleteButton.tintColor = .systemRed
        deleteButton.addTarget(self, action: #selector(deleteTapped), for: .touchUpInside)
        deleteButton.isHidden = true
        mainStackView.addArrangedSubview(deleteButton)
        
        NSLayoutConstraint.activate([
            mainStackView.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 8),
            mainStackView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 16),
            mainStackView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -16),
            mainStackView.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -8),
            
            emojiLabel.widthAnchor.constraint(equalToConstant: 32),
            emojiLabel.heightAnchor.constraint(equalToConstant: 32),
            
            avatarContainer.widthAnchor.constraint(equalToConstant: 40),
            avatarContainer.heightAnchor.constraint(equalToConstant: 40),
            
            avatarImageView.topAnchor.constraint(equalTo: avatarContainer.topAnchor),
            avatarImageView.leadingAnchor.constraint(equalTo: avatarContainer.leadingAnchor),
            avatarImageView.trailingAnchor.constraint(equalTo: avatarContainer.trailingAnchor),
            avatarImageView.bottomAnchor.constraint(equalTo: avatarContainer.bottomAnchor),
            
            initialsLabel.topAnchor.constraint(equalTo: avatarContainer.topAnchor),
            initialsLabel.leadingAnchor.constraint(equalTo: avatarContainer.leadingAnchor),
            initialsLabel.trailingAnchor.constraint(equalTo: avatarContainer.trailingAnchor),
            initialsLabel.bottomAnchor.constraint(equalTo: avatarContainer.bottomAnchor),
            
            deleteButton.widthAnchor.constraint(equalToConstant: 32),
            deleteButton.heightAnchor.constraint(equalToConstant: 32)
        ])
        
        // Set content hugging priority separately (returns Void, not a constraint)
        nameLabel.setContentHuggingPriority(.defaultLow, for: .horizontal)
    }
    
    func configure(emoji: String, user: User, canDelete: Bool) {
        emojiLabel.text = emoji
        nameLabel.text = user.name ?? user.uid ?? "?"
        deleteButton.isHidden = !canDelete
        
        // Reset avatar
        avatarImageView.image = nil
        initialsLabel.isHidden = false
        
        // Load avatar image
        if let avatarUrl = user.avatar, !avatarUrl.isEmpty {
            if let url = URL(string: avatarUrl) {
                URLSession.shared.dataTask(with: url) { [weak self] data, _, _ in
                    guard let data = data, let image = UIImage(data: data) else { return }
                    DispatchQueue.main.async {
                        self?.avatarImageView.image = image
                        self?.initialsLabel.isHidden = true
                    }
                }.resume()
            } else if FileManager.default.fileExists(atPath: avatarUrl),
                      let image = UIImage(contentsOfFile: avatarUrl) {
                avatarImageView.image = image
                initialsLabel.isHidden = true
            }
        }
        
        // Show initials if no image
        if avatarImageView.image == nil {
            initialsLabel.text = String((user.name ?? user.uid ?? "?").prefix(1)).uppercased()
            initialsLabel.isHidden = false
        }
    }
    
    @objc private func deleteTapped() {
        onDeleteTapped?()
    }
}
