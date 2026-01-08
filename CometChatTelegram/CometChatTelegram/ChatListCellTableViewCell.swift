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
        avatarView.addSubview(avatarLabel)
        contentView.addSubview(nameLabel)
        contentView.addSubview(lastMessageLabel)

        NSLayoutConstraint.activate([
            // Avatar
            avatarView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 16),
            avatarView.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 12),
            avatarView.widthAnchor.constraint(equalToConstant: 48),
            avatarView.heightAnchor.constraint(equalToConstant: 48),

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

        // Name + avatar
        if let user = conversation.conversationWith as? User {

            nameLabel.text = user.name
            avatarLabel.text = String(user.name?.prefix(1) ?? "?").uppercased()

            // Load user avatar
            if let avatarUrl = user.avatar, !avatarUrl.isEmpty {
                if avatarUrl.hasPrefix("http://") || avatarUrl.hasPrefix("https://") {
                    // Remote URL
                    if let url = URL(string: avatarUrl) {
                        loadAvatar(from: url)
                    } else {
                        // Invalid URL, use placeholder
                        avatarView.backgroundColor = .systemBlue
                        avatarLabel.isHidden = false
                    }
                } else if FileManager.default.fileExists(atPath: avatarUrl) {
                    // Local file path
                    if let image = UIImage(contentsOfFile: avatarUrl) {
                        let imageView = UIImageView(image: image)
                        imageView.frame = avatarView.bounds
                        imageView.contentMode = .scaleAspectFill
                        imageView.layer.cornerRadius = 24
                        imageView.clipsToBounds = true
                        avatarView.subviews.forEach { $0.removeFromSuperview() }
                        avatarView.addSubview(imageView)
                        avatarLabel.isHidden = true
                    } else {
                        avatarView.backgroundColor = .systemBlue
                        avatarLabel.isHidden = false
                    }
                } else {
                    // Invalid path, use placeholder
                    avatarView.backgroundColor = .systemBlue
                    avatarLabel.isHidden = false
                }
            } else {
                // No avatar URL, use placeholder
                avatarView.backgroundColor = .systemBlue
                avatarLabel.isHidden = false
            }

        } else if let group = conversation.conversationWith as? Group {

            nameLabel.text = group.name
            avatarLabel.text = String(group.name?.prefix(1) ?? "?").uppercased()
            avatarView.backgroundColor = .systemGreen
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

    private func loadAvatar(from url: URL) {
        URLSession.shared.dataTask(with: url) { [weak self] data, response, error in
            guard let self = self,
                  let data = data,
                  error == nil,
                  let image = UIImage(data: data) else {
                // On error, show placeholder
                DispatchQueue.main.async {
                    self?.avatarView.backgroundColor = .systemBlue
                    self?.avatarLabel.isHidden = false
                }
                return
            }
            
            DispatchQueue.main.async {
                let imageView = UIImageView(image: image)
                imageView.frame = self.avatarView.bounds
                imageView.contentMode = .scaleAspectFill
                imageView.layer.cornerRadius = 24
                imageView.clipsToBounds = true

                self.avatarView.subviews.forEach { $0.removeFromSuperview() }
                self.avatarView.addSubview(imageView)
                self.avatarLabel.isHidden = true
            }
        }.resume()
    }
}

