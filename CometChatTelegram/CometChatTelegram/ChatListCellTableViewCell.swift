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

            if let avatarUrl = user.avatar, let url = URL(string: avatarUrl) {
                loadAvatar(from: url)
            } else {
                avatarView.backgroundColor = .systemBlue
            }

        } else if let group = conversation.conversationWith as? Group {

            nameLabel.text = group.name
            avatarLabel.text = String(group.name?.prefix(1) ?? "?").uppercased()
            avatarView.backgroundColor = .systemGreen
        }

        // Last message - filter out deleted messages, ActionMessages, and handle all cases
        if let lastMessage = conversation.lastMessage {
            // Filter out ActionMessages (system messages)
            if lastMessage is ActionMessage {
                lastMessageLabel.text = "Start the conversation"
                lastMessageLabel.isHidden = false
                return
            }
            
            // Filter out deleted messages
            if lastMessage.deletedAt > 0 {
                lastMessageLabel.text = "Start the conversation"
                lastMessageLabel.isHidden = false
                return
            }
            
            if let textMessage = lastMessage as? TextMessage {
                // Check if message is deleted or empty
                if textMessage.deletedAt == 0 && !textMessage.text.isEmpty {
                    lastMessageLabel.text = textMessage.text
                    lastMessageLabel.isHidden = false
                } else {
                    // Message is deleted or empty - show "Start the conversation"
                    lastMessageLabel.text = "Start the conversation"
                    lastMessageLabel.isHidden = false
                }
            } else if lastMessage is MediaMessage {
                // Media messages
                lastMessageLabel.text = "📎 Media"
                lastMessageLabel.isHidden = false
            } else {
                // Other message types (custom, etc.)
                lastMessageLabel.text = "Message"
                lastMessageLabel.isHidden = false
            }
        } else {
            // No last message - show "Start the conversation"
            lastMessageLabel.text = "Start the conversation"
            lastMessageLabel.isHidden = false
        }
    }



    // MARK: - Avatar Loader

    private func loadAvatar(from url: URL) {
        URLSession.shared.dataTask(with: url) { [weak self] data, _, _ in
            guard let data = data else { return }
            DispatchQueue.main.async {
                let imageView = UIImageView(image: UIImage(data: data))
                imageView.frame = self?.avatarView.bounds ?? .zero
                imageView.contentMode = .scaleAspectFill
                imageView.layer.cornerRadius = 24
                imageView.clipsToBounds = true

                self?.avatarView.subviews.forEach { $0.removeFromSuperview() }
                self?.avatarView.addSubview(imageView)
            }
        }.resume()
    }
}

