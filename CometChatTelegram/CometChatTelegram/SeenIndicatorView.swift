//
//  SeenIndicatorView.swift
//  CometChatTelegram
//
//  Instagram-style "seen by" indicator for group messages
//

import UIKit
import CometChatSDK

class SeenIndicatorView: UIView {
    
    // MARK: - Constants
    private let avatarSize: CGFloat = 16
    private let avatarSpacing: CGFloat = -4 // Negative for overlap
    private let maxVisibleAvatars = 3
    private let borderWidth: CGFloat = 1.5
    
    // MARK: - UI Components
    private let stackView = UIStackView()
    private let moreLabel = UILabel()
    
    // MARK: - State
    private var avatarViews: [UIImageView] = []
    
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
        
        // Stack view for avatars
        stackView.translatesAutoresizingMaskIntoConstraints = false
        stackView.axis = .horizontal
        stackView.spacing = avatarSpacing
        stackView.alignment = .center
        stackView.distribution = .fill
        addSubview(stackView)
        
        // "+N" label for additional users
        moreLabel.translatesAutoresizingMaskIntoConstraints = false
        moreLabel.font = .systemFont(ofSize: 11, weight: .medium)
        moreLabel.textColor = .secondaryLabel
        moreLabel.isHidden = true
        addSubview(moreLabel)
        
        NSLayoutConstraint.activate([
            stackView.leadingAnchor.constraint(equalTo: leadingAnchor),
            stackView.topAnchor.constraint(equalTo: topAnchor),
            stackView.bottomAnchor.constraint(equalTo: bottomAnchor),
            
            moreLabel.leadingAnchor.constraint(equalTo: stackView.trailingAnchor, constant: 4),
            moreLabel.centerYAnchor.constraint(equalTo: stackView.centerYAnchor),
            moreLabel.trailingAnchor.constraint(equalTo: trailingAnchor)
        ])
    }
    
    // MARK: - Configuration
    
    /// Configure with list of users who have read the message
    /// - Parameters:
    ///   - readByUsers: Array of users who have read the message (excluding sender)
    ///   - currentUserId: Current logged-in user's UID (to exclude from display)
    func configure(readByUsers: [User], currentUserId: String?) {
        // Clear existing avatars
        clearAvatars()
        
        // Filter out current user (sender) from the list
        let filteredUsers = readByUsers.filter { user in
            guard let uid = user.uid else { return false }
            return uid != currentUserId
        }
        
        guard !filteredUsers.isEmpty else {
            isHidden = true
            return
        }
        
        isHidden = false
        
        // Take up to maxVisibleAvatars
        let usersToShow = Array(filteredUsers.prefix(maxVisibleAvatars))
        let remainingCount = max(0, filteredUsers.count - maxVisibleAvatars)
        
        // Create avatar views
        for (index, user) in usersToShow.enumerated() {
            let avatarView = createAvatarView(for: user)
            avatarViews.append(avatarView)
            stackView.addArrangedSubview(avatarView)
            
            // Animate appearance
            animateAvatarAppearance(avatarView, delay: Double(index) * 0.05)
        }
        
        // Show "+N" label if there are more users
        if remainingCount > 0 {
            moreLabel.text = "+\(remainingCount)"
            moreLabel.isHidden = false
            
            // Animate label appearance
            moreLabel.alpha = 0
            moreLabel.transform = CGAffineTransform(scaleX: 0.8, y: 0.8)
            UIView.animate(withDuration: 0.2, delay: Double(usersToShow.count) * 0.05, options: .curveEaseOut, animations: {
                self.moreLabel.alpha = 1
                self.moreLabel.transform = .identity
            })
        } else {
            moreLabel.isHidden = true
        }
    }
    
    // MARK: - Avatar Creation
    
    private func createAvatarView(for user: User) -> UIImageView {
        let imageView = UIImageView()
        imageView.translatesAutoresizingMaskIntoConstraints = false
        imageView.contentMode = .scaleAspectFill
        imageView.clipsToBounds = true
        imageView.layer.cornerRadius = avatarSize / 2
        imageView.layer.borderWidth = borderWidth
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
            // Load from URL (you may want to use a proper image loading library in production)
            loadImage(from: avatarUrl, imageView: imageView)
        } else {
            // Fallback to initials
            setInitialsAvatar(for: user, imageView: imageView)
        }
    }
    
    private func loadImage(from urlString: String, imageView: UIImageView) {
        guard let url = URL(string: urlString) else {
            return
        }
        
        // Simple async image loading (in production, use SDWebImage or similar)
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
        // Create initials label
        let initialsLabel = UILabel()
        initialsLabel.text = String((user.name?.prefix(1) ?? user.uid?.prefix(1) ?? "?").uppercased())
        initialsLabel.font = .systemFont(ofSize: 8, weight: .semibold)
        initialsLabel.textColor = .label
        initialsLabel.textAlignment = .center
        initialsLabel.backgroundColor = .systemGray4
        
        // Add as subview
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
        
        UIView.animate(withDuration: 0.3, delay: delay, usingSpringWithDamping: 0.6, initialSpringVelocity: 0.5, options: .curveEaseOut, animations: {
            avatarView.alpha = 1
            avatarView.transform = .identity
        })
    }
    
    // MARK: - Cleanup
    
    private func clearAvatars() {
        avatarViews.forEach { $0.removeFromSuperview() }
        avatarViews.removeAll()
        stackView.arrangedSubviews.forEach { $0.removeFromSuperview() }
        moreLabel.isHidden = true
        moreLabel.alpha = 1
        moreLabel.transform = .identity
    }
    
    // MARK: - Reuse
    
    /// Reset the view for cell reuse
    func reset() {
        clearAvatars()
        isHidden = true
    }
}
