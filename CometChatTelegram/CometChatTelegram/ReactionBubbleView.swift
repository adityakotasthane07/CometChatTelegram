//
//  ReactionBubbleView.swift
//  CometChatTelegram
//
//  Instagram-style reaction bubble with emoji and stacked avatars
//

import UIKit
import CometChatSDK

class ReactionBubbleView: UIView {
    
    // MARK: - Constants
    private let avatarSize: CGFloat = 12
    private let avatarSpacing: CGFloat = -3 // Negative for overlap
    private let maxVisibleAvatars = 3
    private let bubblePadding: CGFloat = 6
    
    // MARK: - UI Components
    private let bubbleBackgroundView = UIView()
    private let contentStackView = UIStackView()
    private let emojiLabel = UILabel()
    private let avatarStackView = UIStackView()
    private let countLabel = UILabel()
    
    // MARK: - State
    private var avatarViews: [UIImageView] = []
    private var reactionEmoji: String = ""
    private var reactionCount: Int = 0
    private var reactedByUsers: [User] = []
    
    // MARK: - Initialization
    
    override init(frame: CGRect) {
        super.init(frame: frame)
        setupUI()
    }
    
    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setupUI()
    }
    
    // MARK: - UI Setup
    
    private func setupUI() {
        translatesAutoresizingMaskIntoConstraints = false
        
        // Bubble background (rounded pill)
        bubbleBackgroundView.translatesAutoresizingMaskIntoConstraints = false
        bubbleBackgroundView.backgroundColor = UIColor.systemBackground.withAlphaComponent(0.95)
        bubbleBackgroundView.layer.cornerRadius = 16
        bubbleBackgroundView.layer.shadowColor = UIColor.black.cgColor
        bubbleBackgroundView.layer.shadowOffset = CGSize(width: 0, height: 1)
        bubbleBackgroundView.layer.shadowRadius = 2
        bubbleBackgroundView.layer.shadowOpacity = 0.1
        addSubview(bubbleBackgroundView)
        
        // Content stack (horizontal: emoji + avatars + count)
        contentStackView.translatesAutoresizingMaskIntoConstraints = false
        contentStackView.axis = .horizontal
        contentStackView.spacing = 4
        contentStackView.alignment = .center
        contentStackView.distribution = .fill
        bubbleBackgroundView.addSubview(contentStackView)
        
        // Emoji label
        emojiLabel.translatesAutoresizingMaskIntoConstraints = false
        emojiLabel.font = .systemFont(ofSize: 16)
        emojiLabel.textAlignment = .center
        contentStackView.addArrangedSubview(emojiLabel)
        
        // Avatar stack view
        avatarStackView.translatesAutoresizingMaskIntoConstraints = false
        avatarStackView.axis = .horizontal
        avatarStackView.spacing = avatarSpacing
        avatarStackView.alignment = .center
        avatarStackView.distribution = .fill
        contentStackView.addArrangedSubview(avatarStackView)
        
        // Count label (optional)
        countLabel.translatesAutoresizingMaskIntoConstraints = false
        countLabel.font = .systemFont(ofSize: 12, weight: .medium)
        countLabel.textColor = .secondaryLabel
        countLabel.isHidden = true
        contentStackView.addArrangedSubview(countLabel)
        
        NSLayoutConstraint.activate([
            // Bubble background
            bubbleBackgroundView.topAnchor.constraint(equalTo: topAnchor),
            bubbleBackgroundView.leadingAnchor.constraint(equalTo: leadingAnchor),
            bubbleBackgroundView.trailingAnchor.constraint(equalTo: trailingAnchor),
            bubbleBackgroundView.bottomAnchor.constraint(equalTo: bottomAnchor),
            
            // Content stack
            contentStackView.topAnchor.constraint(equalTo: bubbleBackgroundView.topAnchor, constant: bubblePadding),
            contentStackView.leadingAnchor.constraint(equalTo: bubbleBackgroundView.leadingAnchor, constant: bubblePadding),
            contentStackView.trailingAnchor.constraint(equalTo: bubbleBackgroundView.trailingAnchor, constant: -bubblePadding),
            contentStackView.bottomAnchor.constraint(equalTo: bubbleBackgroundView.bottomAnchor, constant: -bubblePadding),
            
            // Emoji label size
            emojiLabel.widthAnchor.constraint(equalToConstant: 20),
            emojiLabel.heightAnchor.constraint(equalToConstant: 20)
        ])
    }
    
    // MARK: - Configuration
    
    /// Configure reaction bubble with emoji, users who reacted, and count
    func configure(emoji: String, reactedByUsers: [User], totalCount: Int, currentUserId: String?) {
        self.reactionEmoji = emoji
        self.reactedByUsers = reactedByUsers
        self.reactionCount = totalCount
        
        // Set emoji
        emojiLabel.text = emoji
        
        // Clear existing avatars
        clearAvatars()
        
        // Filter out current user if needed
        let filteredUsers = reactedByUsers.filter { user in
            guard let uid = user.uid else { return false }
            return uid != currentUserId
        }
        
        // Show avatars if in group chat and we have users
        if !filteredUsers.isEmpty {
            let usersToShow = Array(filteredUsers.prefix(maxVisibleAvatars))
            let remainingCount = max(0, filteredUsers.count - maxVisibleAvatars)
            
            // Create avatar views
            for (index, user) in usersToShow.enumerated() {
                let avatarView = createAvatarView(for: user)
                avatarViews.append(avatarView)
                avatarStackView.addArrangedSubview(avatarView)
                
                // Animate appearance
                animateAvatarAppearance(avatarView, delay: Double(index) * 0.05)
            }
            
            // Show count if there are more users or if total count > visible avatars
            if remainingCount > 0 || totalCount > maxVisibleAvatars {
                countLabel.text = "\(totalCount)"
                countLabel.isHidden = false
            } else {
                countLabel.isHidden = true
            }
        } else {
            // No users to show, but might have count
            if totalCount > 0 {
                countLabel.text = "\(totalCount)"
                countLabel.isHidden = false
            } else {
                countLabel.isHidden = true
            }
        }
    }
    
    // MARK: - Avatar Creation
    
    private func createAvatarView(for user: User) -> UIImageView {
        let imageView = UIImageView()
        imageView.translatesAutoresizingMaskIntoConstraints = false
        imageView.contentMode = .scaleAspectFill
        imageView.clipsToBounds = true
        imageView.layer.cornerRadius = avatarSize / 2
        imageView.layer.borderWidth = 1
        imageView.layer.borderColor = UIColor.systemBackground.cgColor
        imageView.backgroundColor = .systemGray5
        
        // Set size constraints
        NSLayoutConstraint.activate([
            imageView.widthAnchor.constraint(equalToConstant: avatarSize),
            imageView.heightAnchor.constraint(equalToConstant: avatarSize)
        ])
        
        // Load avatar image
        loadAvatarImage(for: user, imageView: imageView)
        
        return imageView
    }
    
    private func loadAvatarImage(for user: User, imageView: UIImageView) {
        // Try to get avatar URL - use whatever comes from server
        if let avatarUrl = user.avatar, !avatarUrl.isEmpty {
            loadImage(from: avatarUrl, imageView: imageView)
        } else {
            // Fallback to initials
            setInitialsAvatar(for: user, imageView: imageView)
        }
    }
    
    private func loadImage(from urlString: String, imageView: UIImageView) {
        guard let url = URL(string: urlString) else { return }
        
        DispatchQueue.global(qos: .userInitiated).async {
            if let data = try? Data(contentsOf: url),
               let image = UIImage(data: data) {
                DispatchQueue.main.async {
                    imageView.image = image
                }
            }
        }
    }
    
    private func setInitialsAvatar(for user: User, imageView: UIImageView) {
        let initialsLabel = UILabel()
        initialsLabel.text = String((user.name?.prefix(1) ?? user.uid?.prefix(1) ?? "?").uppercased())
        initialsLabel.font = .systemFont(ofSize: 6, weight: .semibold)
        initialsLabel.textColor = .label
        initialsLabel.textAlignment = .center
        initialsLabel.backgroundColor = .systemGray4
        
        imageView.addSubview(initialsLabel)
        initialsLabel.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            initialsLabel.centerXAnchor.constraint(equalTo: imageView.centerXAnchor),
            initialsLabel.centerYAnchor.constraint(equalTo: imageView.centerYAnchor),
            initialsLabel.widthAnchor.constraint(equalTo: imageView.widthAnchor),
            initialsLabel.heightAnchor.constraint(equalTo: imageView.heightAnchor)
        ])
    }
    
    // MARK: - Animation
    
    private func animateAvatarAppearance(_ avatarView: UIView, delay: TimeInterval) {
        avatarView.alpha = 0
        avatarView.transform = CGAffineTransform(scaleX: 0.5, y: 0.5)
        
        UIView.animate(withDuration: 0.25, delay: delay, usingSpringWithDamping: 0.7, initialSpringVelocity: 0.5, options: .curveEaseOut, animations: {
            avatarView.alpha = 1
            avatarView.transform = .identity
        })
    }
    
    func animateBubbleAppearance() {
        alpha = 0
        transform = CGAffineTransform(scaleX: 0.8, y: 0.8)
        
        UIView.animate(withDuration: 0.3, delay: 0, usingSpringWithDamping: 0.6, initialSpringVelocity: 0.5, options: .curveEaseOut, animations: {
            self.alpha = 1
            self.transform = .identity
        })
    }
    
    // MARK: - Cleanup
    
    private func clearAvatars() {
        avatarViews.forEach { $0.removeFromSuperview() }
        avatarViews.removeAll()
        avatarStackView.arrangedSubviews.forEach { $0.removeFromSuperview() }
    }
    
    // MARK: - Reuse
    
    func reset() {
        clearAvatars()
        emojiLabel.text = nil
        countLabel.text = nil
        countLabel.isHidden = true
        alpha = 1
        transform = .identity
    }
}
