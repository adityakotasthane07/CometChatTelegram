//
//  ChatListCellTableViewCell.swift
//  CometChatTelegram
//
//  Created by Aditya on 05/01/26.
//

import UIKit
import CometChatSDK

class ChatListCellTableViewCell: UITableViewCell {

    static let identifier = "ChatListCellTableViewCell"

    // MARK: - UI Elements

    private let avatarView: UIView = {
        let view = UIView()
        view.translatesAutoresizingMaskIntoConstraints = false
        view.backgroundColor = .systemBlue
        view.layer.cornerRadius = 24
        view.clipsToBounds = true
        return view
    }()
    
    private let avatarImageView: UIImageView = {
        let imageView = UIImageView()
        imageView.translatesAutoresizingMaskIntoConstraints = false
        // Use scaleAspectFill for proper cropping (Instagram/Telegram style)
        imageView.contentMode = .scaleAspectFill
        imageView.clipsToBounds = true
        imageView.layer.cornerRadius = 24
        imageView.isHidden = true
        // Enable retina-safe rendering
        imageView.layer.shouldRasterize = false // Let system handle scaling
        imageView.layer.rasterizationScale = UIScreen.main.scale
        return imageView
    }()

    private let avatarLabel: UILabel = {
        let label = UILabel()
        label.translatesAutoresizingMaskIntoConstraints = false
        label.textColor = .white
        label.font = .boldSystemFont(ofSize: 18)
        label.textAlignment = .center
        return label
    }()

    private let nameLabel: UILabel = {
        let label = UILabel()
        label.translatesAutoresizingMaskIntoConstraints = false
        label.font = .boldSystemFont(ofSize: 16)
        label.textColor = .label
        return label
    }()

    private let lastMessageLabel: UILabel = {
        let label = UILabel()
        label.translatesAutoresizingMaskIntoConstraints = false
        label.font = .systemFont(ofSize: 14)
        label.textColor = .secondaryLabel
        label.numberOfLines = 1
        return label
    }()

    // MARK: - Initializers

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        setupUI()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setupUI()
    }

    // MARK: - UI Setup

    private func setupUI() {

        selectionStyle = .none

        contentView.addSubview(avatarView)
        avatarView.addSubview(avatarImageView)
        avatarView.addSubview(avatarLabel)
        contentView.addSubview(nameLabel)
        contentView.addSubview(lastMessageLabel)

        NSLayoutConstraint.activate([
            // Avatar
            avatarView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 16),
            avatarView.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 12),
            avatarView.widthAnchor.constraint(equalToConstant: 48),
            avatarView.heightAnchor.constraint(equalToConstant: 48),
            
            // Avatar image view (fills avatar view)
            avatarImageView.topAnchor.constraint(equalTo: avatarView.topAnchor),
            avatarImageView.leadingAnchor.constraint(equalTo: avatarView.leadingAnchor),
            avatarImageView.trailingAnchor.constraint(equalTo: avatarView.trailingAnchor),
            avatarImageView.bottomAnchor.constraint(equalTo: avatarView.bottomAnchor),

            avatarLabel.centerXAnchor.constraint(equalTo: avatarView.centerXAnchor),
            avatarLabel.centerYAnchor.constraint(equalTo: avatarView.centerYAnchor),

            // Name label - positioned right below avatar top
            nameLabel.topAnchor.constraint(equalTo: avatarView.topAnchor),
            nameLabel.leadingAnchor.constraint(equalTo: avatarView.trailingAnchor, constant: 12),
            nameLabel.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -16),

            // Last message label - positioned directly below name
            lastMessageLabel.topAnchor.constraint(equalTo: nameLabel.bottomAnchor, constant: 2),
            lastMessageLabel.leadingAnchor.constraint(equalTo: nameLabel.leadingAnchor),
            lastMessageLabel.trailingAnchor.constraint(equalTo: nameLabel.trailingAnchor),
            lastMessageLabel.bottomAnchor.constraint(lessThanOrEqualTo: contentView.bottomAnchor, constant: -12)
        ])
    }

    // MARK: - Configure Cell

    func configure(with conversation: Conversation) {
        // Reset avatar state
        avatarImageView.image = nil
        avatarImageView.isHidden = true
        avatarLabel.isHidden = false
        avatarView.backgroundColor = .systemBlue

        // Name + avatar
        if let user = conversation.conversationWith as? User {
            nameLabel.text = user.name
            avatarLabel.text = String(user.name?.prefix(1) ?? "?").uppercased()

            // Load user avatar - use whatever URL comes from server
            if let avatarUrl = user.avatar, !avatarUrl.isEmpty {
                // Try to load as URL first
                if let url = URL(string: avatarUrl) {
                    loadAvatar(from: url)
                } else if FileManager.default.fileExists(atPath: avatarUrl) {
                    // Try as local file path
                    if let image = UIImage(contentsOfFile: avatarUrl) {
                        showAvatarImage(image)
                    } else {
                        showPlaceholderAvatar(color: .systemBlue)
                    }
                } else {
                    // If URL creation fails, try to load anyway (server might provide valid URL)
                    if let url = URL(string: avatarUrl) {
                        loadAvatar(from: url)
                    } else {
                        showPlaceholderAvatar(color: .systemBlue)
                    }
                }
            } else {
                // No avatar URL, use placeholder
                showPlaceholderAvatar(color: .systemBlue)
            }

        } else if let group = conversation.conversationWith as? Group {
            nameLabel.text = group.name
            avatarLabel.text = String(group.name?.prefix(1) ?? "?").uppercased()
            
            // Load group avatar - use whatever URL comes from server
            if let avatarUrl = group.icon, !avatarUrl.isEmpty {
                // Try to load as URL first
                if let url = URL(string: avatarUrl) {
                    loadAvatar(from: url)
                } else if FileManager.default.fileExists(atPath: avatarUrl) {
                    // Try as local file path
                    if let image = UIImage(contentsOfFile: avatarUrl) {
                        showAvatarImage(image)
                    } else {
                        showPlaceholderAvatar(color: .systemGreen)
                    }
                } else {
                    // If URL creation fails, try to load anyway (server might provide valid URL)
                    if let url = URL(string: avatarUrl) {
                        loadAvatar(from: url)
                    } else {
                        showPlaceholderAvatar(color: .systemGreen)
                    }
                }
            } else {
                // No avatar URL, use placeholder
                showPlaceholderAvatar(color: .systemGreen)
            }
        }

        // Last message - filter out deleted messages, ActionMessages, and handle all cases
        let conversationName = (conversation.conversationWith as? User)?.name ?? (conversation.conversationWith as? Group)?.name ?? "Unknown"
        let conversationType = conversation.conversationWith is User ? "User" : "Group"
        
        if let lastMessage = conversation.lastMessage {
            print("📱 [LAST MESSAGE] \(conversationType): \(conversationName)")
            print("   └─ conversation.lastMessage: ID=\(lastMessage.id), Type=\(type(of: lastMessage)), deletedAt=\(lastMessage.deletedAt)")
            
            if let textMessage = lastMessage as? TextMessage {
                print("   └─ Text: '\(textMessage.text)'")
            }
            
            // Filter out ActionMessages (system messages) - fetch last valid message
            if lastMessage is ActionMessage {
                print("   └─ ⚠️ ActionMessage detected, omitting and fetching last valid message...")
                // Show placeholder immediately, then update when fetch completes
                lastMessageLabel.text = "Start the conversation"
                lastMessageLabel.isHidden = false
                fetchLastValidMessage(for: conversation)
                return
            }
            
            // Filter out deleted messages - fetch last valid message immediately
            if lastMessage.deletedAt > 0 {
                print("   └─ ⚠️ Deleted message detected (deletedAt=\(lastMessage.deletedAt)), omitting and fetching previous valid message...")
                // Show placeholder immediately, then update when fetch completes
                lastMessageLabel.text = "Start the conversation"
                lastMessageLabel.isHidden = false
                fetchLastValidMessage(for: conversation)
                return
            }
            
            if let textMessage = lastMessage as? TextMessage {
                // Check if message is deleted or empty
                if textMessage.deletedAt == 0 && !textMessage.text.isEmpty {
                    print("   └─ ✅ Using conversation.lastMessage: '\(textMessage.text)'")
                    lastMessageLabel.text = textMessage.text
                    lastMessageLabel.isHidden = false
                } else {
                    // Message is deleted or empty - fetch last valid message
                    print("   └─ ⚠️ Empty or deleted text message, omitting and fetching previous valid message...")
                    // Show placeholder immediately, then update when fetch completes
                    lastMessageLabel.text = "Start the conversation"
                    lastMessageLabel.isHidden = false
                    fetchLastValidMessage(for: conversation)
                }
            } else if lastMessage is MediaMessage {
                // Media messages
                print("   └─ ✅ Using conversation.lastMessage: 📎 Media")
                lastMessageLabel.text = "📎 Media"
                lastMessageLabel.isHidden = false
            } else {
                // Other message types (custom, etc.)
                print("   └─ ⚠️ Unknown message type: \(type(of: lastMessage))")
                lastMessageLabel.text = "Message"
                lastMessageLabel.isHidden = false
            }
        } else {
            // No last message - show "Start the conversation"
            print("📱 [LAST MESSAGE] \(conversationType): \(conversationName)")
            print("   └─ ❌ No conversation.lastMessage, showing 'Start the conversation'")
            lastMessageLabel.text = "Start the conversation"
            lastMessageLabel.isHidden = false
        }
    }
    
    // Fetch the last valid (non-ActionMessage, non-deleted) message for the conversation
    private func fetchLastValidMessage(for conversation: Conversation) {
        let request: MessagesRequest?
        let conversationName = (conversation.conversationWith as? User)?.name ?? (conversation.conversationWith as? Group)?.name ?? "Unknown"
        
        if let user = conversation.conversationWith as? User, let uid = user.uid {
            print("🔍 Fetching last message for: \(conversationName)")
            request = MessagesRequest.MessageRequestBuilder()
                .set(uid: uid)
                .set(limit: 50)
                .hideDeletedMessages(hide: true)
                .hideReplies(hide: true)
                .build()
        } else if let group = conversation.conversationWith as? Group, !group.guid.isEmpty {
            print("🔍 Fetching last message for: \(conversationName)")
            request = MessagesRequest.MessageRequestBuilder()
                .set(guid: group.guid)
                .set(limit: 50)
                .hideDeletedMessages(hide: true)
                .hideReplies(hide: true)
                .build()
        } else {
            return
        }
        
        guard let messagesRequest = request else { return }
        
        messagesRequest.fetchPrevious(onSuccess: { [weak self] messages in
            DispatchQueue.main.async {
                guard let self = self else { return }
                
                // Filter out deleted, ActionMessages, and empty messages
                let validMessage = messages?.first { message in
                    guard !(message is ActionMessage),
                          message.deletedAt == 0,
                          message.id > 0 else { return false }
                    if let textMessage = message as? TextMessage {
                        return !textMessage.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                    }
                    return true
                }
                
                if let message = validMessage {
                    if let textMessage = message as? TextMessage {
                        self.lastMessageLabel.text = textMessage.text
                        print("✅ Last message: '\(textMessage.text)'")
                    } else if message is MediaMessage {
                        self.lastMessageLabel.text = "📎 Media"
                    } else {
                        self.lastMessageLabel.text = "Message"
                    }
                }
                self.lastMessageLabel.isHidden = false
            }
        }, onError: { [weak self] _ in
            DispatchQueue.main.async {
                self?.lastMessageLabel.isHidden = false
            }
        })
    }



    // MARK: - Avatar Loader
    
    private func showAvatarImage(_ image: UIImage) {
        // Ensure image is properly scaled for retina displays
        // Use the image directly - UIImage handles retina scaling automatically
        avatarImageView.image = image
        avatarImageView.isHidden = false
        avatarLabel.isHidden = true
        avatarView.backgroundColor = .clear
        
        // Force layout update to ensure proper rendering
        avatarImageView.setNeedsLayout()
        avatarImageView.layoutIfNeeded()
    }
    
    private func showPlaceholderAvatar(color: UIColor) {
        avatarImageView.image = nil
        avatarImageView.isHidden = true
        avatarLabel.isHidden = false
        avatarView.backgroundColor = color
    }

    private func loadAvatar(from url: URL) {
        // Show placeholder while loading
        avatarImageView.isHidden = true
        avatarLabel.isHidden = false
        
        // Create request with proper cache policy for better performance
        var request = URLRequest(url: url)
        request.cachePolicy = .returnCacheDataElseLoad
        request.timeoutInterval = 10.0
        
        URLSession.shared.dataTask(with: request) { [weak self] data, response, error in
            guard let self = self else { return }
            
            guard let data = data,
                  error == nil,
                  let image = UIImage(data: data) else {
                // On error, show placeholder
                DispatchQueue.main.async {
                    // Determine placeholder color based on conversation type
                    let color: UIColor = (self.avatarView.backgroundColor == .systemGreen) ? .systemGreen : .systemBlue
                    self.showPlaceholderAvatar(color: color)
                }
                return
            }
            
            // Ensure image is properly decoded on background thread for better performance
            // This prevents UI blocking during image rendering
            let decodedImage = self.decodeImage(image)
            
            DispatchQueue.main.async {
                self.showAvatarImage(decodedImage)
            }
        }.resume()
    }
    
    /// Decode image on background thread to prevent UI blocking
    /// This ensures smooth scrolling even with large images
    private func decodeImage(_ image: UIImage) -> UIImage {
        guard let cgImage = image.cgImage else { return image }
        
        // Create a bitmap context with proper color space for retina rendering
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        let width = cgImage.width
        let height = cgImage.height
        
        // Use 4 bytes per pixel (RGBA) for proper color rendering
        guard let context = CGContext(
            data: nil,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: width * 4,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            return image
        }
        
        // Draw image into context to decode it
        context.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))
        
        // Create new image from decoded context
        guard let decodedCGImage = context.makeImage() else {
            return image
        }
        
        return UIImage(cgImage: decodedCGImage, scale: image.scale, orientation: image.imageOrientation)
    }
    
    override func prepareForReuse() {
        super.prepareForReuse()
        // Reset avatar state
        avatarImageView.image = nil
        avatarImageView.isHidden = true
        avatarLabel.isHidden = false
        avatarView.backgroundColor = .systemBlue
    }
}

