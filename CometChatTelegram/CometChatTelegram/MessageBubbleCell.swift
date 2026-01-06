//
//  MessageBubbleCell.swift
//  CometChatTelegram
//
//  Created by Aditya on 05/01/26.
//

import UIKit
import CometChatSDK

class MessageBubbleCell: UITableViewCell {

    static let identifier = "MessageBubbleCell"

    let bubbleView = UIView()
    private let messageLabel = UILabel()
    private let reactionsContainer = UIStackView()
    private let replyCountButton = UIButton(type: .system)
    
    var onLongPress: ((BaseMessage) -> Void)?
    var onReplyCountTap: ((BaseMessage) -> Void)?
    var onReactionTap: ((BaseMessage) -> Void)?

    private var leadingConstraint: NSLayoutConstraint!
    private var trailingConstraint: NSLayoutConstraint!
    private var reactionsHeightConstraint: NSLayoutConstraint!
    private var replyButtonBottomConstraint: NSLayoutConstraint!
    private var bubbleBottomConstraint: NSLayoutConstraint!
    private var reactionsBottomConstraint: NSLayoutConstraint!
    private var message: BaseMessage?
    private var isOutgoing: Bool = false

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        setupUI()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func setupUI() {
        selectionStyle = .none
        backgroundColor = .clear
        contentView.backgroundColor = .clear

        // Reactions container (above message) - Telegram/Instagram style
        reactionsContainer.translatesAutoresizingMaskIntoConstraints = false
        reactionsContainer.axis = .horizontal
        reactionsContainer.spacing = 6
        reactionsContainer.alignment = .center
        reactionsContainer.distribution = .fill
        reactionsContainer.isHidden = true
        contentView.addSubview(reactionsContainer)
        
        // Reply count button
        replyCountButton.translatesAutoresizingMaskIntoConstraints = false
        replyCountButton.setTitleColor(.systemBlue, for: .normal)
        replyCountButton.titleLabel?.font = .systemFont(ofSize: 13, weight: .medium)
        replyCountButton.contentHorizontalAlignment = .leading
        replyCountButton.addTarget(self, action: #selector(replyCountTapped), for: .touchUpInside)
        replyCountButton.isHidden = true
        contentView.addSubview(replyCountButton)

        bubbleView.translatesAutoresizingMaskIntoConstraints = false
        bubbleView.layer.cornerRadius = 18
        contentView.addSubview(bubbleView)

        messageLabel.translatesAutoresizingMaskIntoConstraints = false
        messageLabel.numberOfLines = 0
        messageLabel.font = .systemFont(ofSize: 16)
        bubbleView.addSubview(messageLabel)

        leadingConstraint = bubbleView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 16)
        trailingConstraint = bubbleView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -16)
        
        // Height constraint for reactions container (will be set to 0 when hidden)
        reactionsHeightConstraint = reactionsContainer.heightAnchor.constraint(equalToConstant: 0)
        reactionsHeightConstraint.priority = UILayoutPriority(999)

        NSLayoutConstraint.activate([
            // Bubble view - positioned at top
            bubbleView.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 2),
            bubbleView.widthAnchor.constraint(lessThanOrEqualTo: contentView.widthAnchor, multiplier: 0.7),
            bubbleView.heightAnchor.constraint(greaterThanOrEqualToConstant: 40),
            
            // Reactions container - positioned 1pt below bubble
            reactionsContainer.topAnchor.constraint(equalTo: bubbleView.bottomAnchor, constant: 1),
            reactionsContainer.leadingAnchor.constraint(equalTo: bubbleView.leadingAnchor, constant: 8),
            reactionsContainer.trailingAnchor.constraint(lessThanOrEqualTo: bubbleView.trailingAnchor, constant: -8),
            reactionsHeightConstraint,
            
            // Reply count button - positioned below reactions
            replyCountButton.topAnchor.constraint(equalTo: reactionsContainer.bottomAnchor, constant: 6),
            replyCountButton.leadingAnchor.constraint(equalTo: bubbleView.leadingAnchor, constant: 12),
            replyCountButton.heightAnchor.constraint(equalToConstant: 24),
            
            // Message label - flexible constraints
            messageLabel.topAnchor.constraint(equalTo: bubbleView.topAnchor, constant: 10),
            messageLabel.leadingAnchor.constraint(equalTo: bubbleView.leadingAnchor, constant: 12),
            messageLabel.trailingAnchor.constraint(equalTo: bubbleView.trailingAnchor, constant: -12),
            messageLabel.bottomAnchor.constraint(lessThanOrEqualTo: bubbleView.bottomAnchor, constant: -10)
        ])
        
        // Create bottom constraints that can be toggled (Instagram style - consistent spacing)
        replyButtonBottomConstraint = replyCountButton.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -8)
        bubbleBottomConstraint = bubbleView.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -8)
        reactionsBottomConstraint = reactionsContainer.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -8) // Reactions hover below bubble
        
        // Initially use bubble bottom constraint (when reply button is hidden)
        bubbleBottomConstraint.isActive = true
        bubbleBottomConstraint.priority = UILayoutPriority(750)
        
        // Add long press gesture
        let longPress = UILongPressGestureRecognizer(target: self, action: #selector(handleLongPress(_:)))
        longPress.minimumPressDuration = 0.5
        contentView.addGestureRecognizer(longPress)
    }
    
    @objc private func replyCountTapped() {
        guard let message = message else { return }
        onReplyCountTap?(message)
    }
    
    private func updateReplyCount(_ count: Int) {
        let hasReactions = !reactionsContainer.isHidden && reactionsContainer.arrangedSubviews.count > 0
        
        if count > 0 {
            let arrowIcon = "arrow.turn.down.right"
            let title = "\(count) \(count == 1 ? "reply" : "replies")"
            let attributedTitle = NSMutableAttributedString()
            
            // Add arrow icon
            let arrowAttachment = NSTextAttachment()
            if let arrowImage = UIImage(systemName: arrowIcon) {
                arrowAttachment.image = arrowImage.withTintColor(.systemBlue)
                arrowAttachment.bounds = CGRect(x: 0, y: -2, width: 14, height: 14)
                attributedTitle.append(NSAttributedString(attachment: arrowAttachment))
                attributedTitle.append(NSAttributedString(string: " "))
            }
            
            // Add count text
            attributedTitle.append(NSAttributedString(string: title, attributes: [
                .foregroundColor: UIColor.systemBlue,
                .font: UIFont.systemFont(ofSize: 13, weight: .medium)
            ]))
            
            replyCountButton.setAttributedTitle(attributedTitle, for: .normal)
            replyCountButton.isHidden = false
            
            // Update bottom constraints
            updateBottomConstraints(hasReactions: hasReactions, hasReplyCount: true)
        } else {
            replyCountButton.isHidden = true
            
            // Update bottom constraints
            updateBottomConstraints(hasReactions: hasReactions, hasReplyCount: false)
        }
    }
    
    @objc private func handleLongPress(_ gesture: UILongPressGestureRecognizer) {
        guard gesture.state == .began, let message = message else { return }
        onLongPress?(message)
    }
    
    private func updateReactions() {
        // Clear existing reaction views
        reactionsContainer.arrangedSubviews.forEach { $0.removeFromSuperview() }
        
        guard let message = message else {
            reactionsContainer.isHidden = true
            reactionsHeightConstraint.constant = 0
            // Update bottom constraints when reactions are hidden
            updateBottomConstraints(hasReactions: false, hasReplyCount: replyCountButton.isHidden == false)
            return
        }
        
        // Get reaction counts from message
        let reactionCounts = message.reactions
        
        // If no reactions, hide the container
        guard !reactionCounts.isEmpty else {
            reactionsContainer.isHidden = true
            reactionsHeightConstraint.constant = 0
            // Update bottom constraints when reactions are hidden
            updateBottomConstraints(hasReactions: false, hasReplyCount: replyCountButton.isHidden == false)
            return
        }
        
        reactionsContainer.isHidden = false
        reactionsHeightConstraint.constant = 24 // Smaller height for reactions row
        
        // Create reaction views for each reaction count (only one emoji per message)
        if let firstReaction = reactionCounts.first {
            let reactionView = createReactionView(emoji: firstReaction.reaction, count: firstReaction.count, reactedByMe: firstReaction.reactedByMe)
            
            // Add tap gesture to reaction
            let tapGesture = UITapGestureRecognizer(target: self, action: #selector(reactionTapped))
            reactionView.addGestureRecognizer(tapGesture)
            reactionView.isUserInteractionEnabled = true
            
            reactionsContainer.addArrangedSubview(reactionView)
        }
        
        // Update bottom constraints when reactions are shown
        updateBottomConstraints(hasReactions: true, hasReplyCount: replyCountButton.isHidden == false)
    }
    
    @objc private func reactionTapped() {
        guard let message = message else { return }
        onReactionTap?(message)
    }
    
    private func updateBottomConstraints(hasReactions: Bool, hasReplyCount: Bool) {
        // Deactivate all bottom constraints first
        bubbleBottomConstraint.isActive = false
        reactionsBottomConstraint.isActive = false
        replyButtonBottomConstraint.isActive = false
        
        // Activate the appropriate bottom constraint based on what's visible
        if hasReplyCount {
            // Reply count is visible - use it as bottom anchor
            replyButtonBottomConstraint.isActive = true
        } else if hasReactions {
            // Reactions are visible - use reactions as bottom anchor (Instagram style - reactions hover below)
            reactionsBottomConstraint.isActive = true
        } else {
            // Only bubble is visible - use bubble as bottom anchor
            bubbleBottomConstraint.isActive = true
        }
    }
    
    private func createReactionView(emoji: String, count: Int, reactedByMe: Bool) -> UIView {
        let container = UIView()
        
        // Smaller size with opaque background
        if reactedByMe {
            container.backgroundColor = UIColor.systemBlue.withAlphaComponent(0.8) // More opaque
            container.layer.borderWidth = 1.5
            container.layer.borderColor = UIColor.systemBlue.cgColor
        } else {
            container.backgroundColor = UIColor.systemGray5.withAlphaComponent(0.8) // More opaque
            container.layer.borderWidth = 1
            container.layer.borderColor = UIColor.systemGray4.cgColor
        }
        
        container.layer.cornerRadius = 12 // Smaller corner radius
        
        let emojiLabel = UILabel()
        emojiLabel.text = emoji
        emojiLabel.font = .systemFont(ofSize: 16) // Smaller font
        emojiLabel.textAlignment = .center
        emojiLabel.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(emojiLabel)
        
        NSLayoutConstraint.activate([
            emojiLabel.centerXAnchor.constraint(equalTo: container.centerXAnchor),
            emojiLabel.centerYAnchor.constraint(equalTo: container.centerYAnchor),
            container.widthAnchor.constraint(equalToConstant: 24), // Smaller width
            container.heightAnchor.constraint(equalToConstant: 24) // Smaller height
        ])
        
        return container
    }

    func configure(message: BaseMessage, isOutgoing: Bool, replyCount: Int = 0) {
        self.message = message
        self.isOutgoing = isOutgoing
        
        // Check if message is deleted first (for any message type)
        if let textMessage = message as? TextMessage {
            if textMessage.deletedAt > 0 {
                // Message is deleted - hide everything and don't display it
                messageLabel.text = ""
                bubbleView.isHidden = true
                reactionsContainer.isHidden = true
                reactionsHeightConstraint.constant = 0
                replyCountButton.isHidden = true
                updateBottomConstraints(hasReactions: false, hasReplyCount: false)
                return
            }
        }
        
        // Ensure bubble is visible for non-deleted messages
        bubbleView.isHidden = false
        
        if let textMessage = message as? TextMessage {
            // Check if text is empty or just whitespace
            let trimmedText = textMessage.text.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmedText.isEmpty {
                // Empty text - don't show "Message", just show empty
                messageLabel.text = ""
            } else {
                messageLabel.text = textMessage.text
            }
        } else {
            // For non-text messages (MediaMessage), check if it's deleted
            // MediaMessage might not have deletedAt, so we show it normally
            // But if it was a text message that got converted, it would be filtered out already
            messageLabel.text = "📎 Media"
        }

        leadingConstraint.isActive = !isOutgoing
        trailingConstraint.isActive = isOutgoing

        if isOutgoing {
            bubbleView.backgroundColor = .systemBlue
            messageLabel.textColor = .white
        } else {
            bubbleView.backgroundColor = .systemGray5
            messageLabel.textColor = .label
        }
        
        // Update reactions
        updateReactions()
        
        // Update reply count
        updateReplyCount(replyCount)

        layoutIfNeeded()
    }
}
