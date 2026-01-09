//
//  ReplyPreviewView.swift
//  CometChatTelegram
//
//  Instagram-style reply preview that appears above the message input bar
//  Shows a preview of the message being replied to with a close button
//

import UIKit
import CometChatSDK

/// Reusable view that displays a reply preview above the input bar
/// Matches Instagram's design: sender name + truncated message + close button
class ReplyPreviewView: UIView {
    
    // MARK: - UI Components
    
    private let containerView = UIView()
    private let dividerLine = UIView()
    private let senderNameLabel = UILabel()
    private let messagePreviewLabel = UILabel()
    private let closeButton = UIButton(type: .system)
    
    // MARK: - Properties
    
    /// Callback when close button is tapped
    var onClose: (() -> Void)?
    
    // MARK: - Initialization
    
    override init(frame: CGRect) {
        super.init(frame: frame)
        setupUI()
    }
    
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
    
    // MARK: - Setup
    
    private func setupUI() {
        backgroundColor = .clear
        translatesAutoresizingMaskIntoConstraints = false
        
        // Container view - holds all content
        containerView.translatesAutoresizingMaskIntoConstraints = false
        containerView.backgroundColor = .secondarySystemBackground
        addSubview(containerView)
        
        // Divider line at top (subtle separator)
        dividerLine.translatesAutoresizingMaskIntoConstraints = false
        dividerLine.backgroundColor = .separator
        containerView.addSubview(dividerLine)
        
        // Close button (X icon) - right side
        closeButton.translatesAutoresizingMaskIntoConstraints = false
        closeButton.setImage(UIImage(systemName: "xmark"), for: .normal)
        closeButton.tintColor = .secondaryLabel
        closeButton.addTarget(self, action: #selector(closeButtonTapped), for: .touchUpInside)
        closeButton.contentMode = .scaleAspectFit
        containerView.addSubview(closeButton)
        
        // Sender name label - top left
        senderNameLabel.translatesAutoresizingMaskIntoConstraints = false
        senderNameLabel.font = .systemFont(ofSize: 13, weight: .semibold)
        senderNameLabel.textColor = .label
        senderNameLabel.numberOfLines = 1
        containerView.addSubview(senderNameLabel)
        
        // Message preview label - below sender name
        messagePreviewLabel.translatesAutoresizingMaskIntoConstraints = false
        messagePreviewLabel.font = .systemFont(ofSize: 13)
        messagePreviewLabel.textColor = .secondaryLabel
        messagePreviewLabel.numberOfLines = 1
        messagePreviewLabel.lineBreakMode = .byTruncatingTail
        containerView.addSubview(messagePreviewLabel)
        
        // Layout constraints
        NSLayoutConstraint.activate([
            // Container fills the view
            containerView.topAnchor.constraint(equalTo: topAnchor),
            containerView.leadingAnchor.constraint(equalTo: leadingAnchor),
            containerView.trailingAnchor.constraint(equalTo: trailingAnchor),
            containerView.bottomAnchor.constraint(equalTo: bottomAnchor),
            
            // Divider line at top
            dividerLine.topAnchor.constraint(equalTo: containerView.topAnchor),
            dividerLine.leadingAnchor.constraint(equalTo: containerView.leadingAnchor),
            dividerLine.trailingAnchor.constraint(equalTo: containerView.trailingAnchor),
            dividerLine.heightAnchor.constraint(equalToConstant: 0.5),
            
            // Close button - right side, centered vertically
            closeButton.trailingAnchor.constraint(equalTo: containerView.trailingAnchor, constant: -12),
            closeButton.centerYAnchor.constraint(equalTo: containerView.centerYAnchor),
            closeButton.widthAnchor.constraint(equalToConstant: 32),
            closeButton.heightAnchor.constraint(equalToConstant: 32),
            
            // Sender name - left side, top
            senderNameLabel.leadingAnchor.constraint(equalTo: containerView.leadingAnchor, constant: 12),
            senderNameLabel.trailingAnchor.constraint(lessThanOrEqualTo: closeButton.leadingAnchor, constant: -8),
            senderNameLabel.topAnchor.constraint(equalTo: containerView.topAnchor, constant: 8),
            
            // Message preview - below sender name
            messagePreviewLabel.leadingAnchor.constraint(equalTo: containerView.leadingAnchor, constant: 12),
            messagePreviewLabel.trailingAnchor.constraint(lessThanOrEqualTo: closeButton.leadingAnchor, constant: -8),
            messagePreviewLabel.topAnchor.constraint(equalTo: senderNameLabel.bottomAnchor, constant: 2),
            messagePreviewLabel.bottomAnchor.constraint(equalTo: containerView.bottomAnchor, constant: -8)
        ])
        
        // Initially hidden
        isHidden = true
        alpha = 0
    }
    
    // MARK: - Configuration
    
    /// Configures the preview with message data
    /// - Parameter message: The message being replied to
    func configure(with message: BaseMessage) {
        // Set sender name
        let senderName = message.sender?.name ?? message.sender?.uid ?? "Unknown"
        senderNameLabel.text = senderName
        
        // Set message preview text (truncated)
        let previewText: String
        if let textMessage = message as? TextMessage {
            previewText = textMessage.text
        } else if let mediaMessage = message as? MediaMessage {
            // Check if it's a file or image based on message type
            // CometChat uses MediaMessage for both images and files
            if mediaMessage.messageType == .file {
                previewText = "File"
            } else {
                previewText = "Photo"
            }
        } else {
            previewText = "Message"
        }
        
        // Truncate if too long (Instagram shows ~50-60 chars)
        let maxLength = 60
        if previewText.count > maxLength {
            let truncated = String(previewText.prefix(maxLength))
            messagePreviewLabel.text = "\(truncated)..."
        } else {
            messagePreviewLabel.text = previewText
        }
    }
    
    // MARK: - Animation
    
    /// Shows the preview with animation
    func show(animated: Bool = true) {
        guard isHidden else { return }
        
        isHidden = false
        
        if animated {
            UIView.animate(withDuration: 0.25, delay: 0, options: .curveEaseOut) {
                self.alpha = 1.0
                self.transform = .identity
            }
        } else {
            alpha = 1.0
            transform = .identity
        }
    }
    
    /// Hides the preview with animation
    func hide(animated: Bool = true) {
        guard !isHidden else { return }
        
        if animated {
            UIView.animate(withDuration: 0.2, delay: 0, options: .curveEaseIn) {
                self.alpha = 0
                self.transform = CGAffineTransform(translationX: 0, y: -10)
            } completion: { _ in
                self.isHidden = true
            }
        } else {
            alpha = 0
            isHidden = true
        }
    }
    
    // MARK: - Actions
    
    @objc private func closeButtonTapped() {
        onClose?()
    }
}
