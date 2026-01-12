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
    private static let imageCache = NSCache<NSNumber, UIImage>()

    let bubbleView = UIView()
    private let dustParticleView = UIView() // Container for dust particle animation (legacy, kept for compatibility)
    private var emitterLayer: CAEmitterLayer? // Legacy emitter (kept for compatibility)
    private var deleteAnimator: MessageDeleteAnimator? // Telegram-style delete animator
    private let messageLabel = UILabel()
    let mediaImageView = UIImageView() // Made internal for frame access
    
    // Reply header UI (Instagram-style reply preview in message bubble)
    private let replyHeaderContainer = UIView()
    private let replyHeaderStackView = UIStackView() // Vertical stack for reply content
    private let replyHeaderContentStack = UIStackView() // Horizontal stack for divider + text
    private let replyHeaderDivider = UIView()
    private let replyHeaderTextStack = UIStackView() // Vertical stack for sender name + preview
    private let replySenderLabel = UILabel()
    private let replyPreviewLabel = UILabel()
    private let fileContainerView = UIView()
    private let fileIconImageView = UIImageView()
    private let fileNameLabel = UILabel()
    private let fileSizeLabel = UILabel()
    private let reactionsContainer = UIStackView()
    private let replyCountButton = UIButton(type: .system)
    private let threadReplyButton = UIButton(type: .system) // Button to view thread for replied messages
    private let editedLabel = UILabel() // Label for edited messages
    private let seenIndicatorView = SeenIndicatorView() // Instagram-style "seen by" indicator for group messages
    private let senderAvatarImageView = UIImageView() // Sender avatar for incoming group messages (Instagram-style)
    private let senderAvatarInitialsLabel = UILabel() // Fallback initials for sender avatar
    
    var onLongPress: ((BaseMessage) -> Void)?
    var onReplyCountTap: ((BaseMessage) -> Void)?
    var onReactionTap: ((BaseMessage) -> Void)?
    var onMediaTap: ((BaseMessage) -> Void)?
    var onImageLoaded: (() -> Void)? // Callback when image loads to update cell height
    var onThreadReplyTap: ((BaseMessage) -> Void)? // Callback when thread reply button is tapped
    var onSwipeToReply: ((BaseMessage) -> Void)? // Callback when swipe-to-reply is triggered
    var onReplyHeaderTap: ((BaseMessage) -> Void)? // Callback when reply header is tapped (scroll to original)
    var onReactionInfoTap: ((BaseMessage) -> Void)? // Callback when reaction bubble is tapped (show reaction info)
    
    // Swipe-to-reply components
    private let swipeContainerView = UIView() // Container that holds all message content
    private let replyIconView = UIView() // Reply icon that appears behind message
    private let replyIconImageView = UIImageView() // Icon image
    private var swipeHandler: SwipeToReplyHandler?
    private var panGestureRecognizer: UIPanGestureRecognizer?

    private var leadingConstraint: NSLayoutConstraint!
    private var trailingConstraint: NSLayoutConstraint!
    private var reactionsLeadingConstraint: NSLayoutConstraint!
    private var reactionsTrailingConstraint: NSLayoutConstraint!
    private var reactionsLeadingToImageConstraint: NSLayoutConstraint?
    private var reactionsTrailingToImageConstraint: NSLayoutConstraint?
    private var reactionsHeightConstraint: NSLayoutConstraint!
    private var replyButtonBottomConstraint: NSLayoutConstraint!
    private var bubbleBottomConstraint: NSLayoutConstraint!
    private var reactionsBottomConstraint: NSLayoutConstraint!
    private var threadReplyBottomConstraint: NSLayoutConstraint!
    private var editedLabelBottomConstraint: NSLayoutConstraint!
    private var seenIndicatorBottomConstraint: NSLayoutConstraint!
    private var seenIndicatorTopToEditedConstraint: NSLayoutConstraint!
    private var seenIndicatorTopToThreadReplyConstraint: NSLayoutConstraint!
    private var seenIndicatorTopToReplyCountConstraint: NSLayoutConstraint!
    private var seenIndicatorTopToBubbleConstraint: NSLayoutConstraint!
    private var senderAvatarLeadingConstraint: NSLayoutConstraint!
    private var senderAvatarTrailingConstraint: NSLayoutConstraint!
    private var senderAvatarWidthConstraint: NSLayoutConstraint!
    private var senderAvatarHeightConstraint: NSLayoutConstraint!
    private var senderAvatarCenterYConstraint: NSLayoutConstraint!
    private var bubbleLeadingWithAvatarConstraint: NSLayoutConstraint?
    private var bubbleLeadingWithoutAvatarConstraint: NSLayoutConstraint?
    private var threadReplyTopToReplyCountConstraint: NSLayoutConstraint!
    private var threadReplyTopToBubbleConstraint: NSLayoutConstraint!
    private var editedLabelTopToThreadReplyConstraint: NSLayoutConstraint!
    private var editedLabelTopToReplyCountConstraint: NSLayoutConstraint!
    private var editedLabelTopToBubbleConstraint: NSLayoutConstraint!
    private var messageLabelTopToBubbleConstraint: NSLayoutConstraint!
    private var messageLabelTopToImageConstraint: NSLayoutConstraint!
    private var messageLabelTopToReplyHeaderConstraint: NSLayoutConstraint!
    private var messageLabelBottomToBubbleConstraint: NSLayoutConstraint!
    // Note: replyHeaderHeightConstraint removed - using stack view intrinsic size
    private var mediaImageViewLeadingConstraint: NSLayoutConstraint?
    private var mediaImageViewTrailingConstraint: NSLayoutConstraint?
    private var mediaImageViewBottomConstraint: NSLayoutConstraint?
    private var messageLabelBottomConstraint: NSLayoutConstraint?
    private var fileContainerHeightConstraint: NSLayoutConstraint?
    private var fileContainerTopConstraint: NSLayoutConstraint?
    private var fileContainerBottomConstraint: NSLayoutConstraint?
    private var fileContainerLeadingConstraint: NSLayoutConstraint?
    private var fileContainerTrailingConstraint: NSLayoutConstraint?
    private var bubbleMinWidthConstraint: NSLayoutConstraint?
    private var replyIconLeadingConstraint: NSLayoutConstraint?
    private var replyIconTrailingConstraint: NSLayoutConstraint?
    
    // Track loaded media to avoid reloading and resizing jitters
    private var loadedMediaId: Int?
    private var message: BaseMessage?
    private var isOutgoing: Bool = false
    private var receiverType: CometChat.ReceiverType = .user
    private var isLatestOutgoingMessage: Bool = false
    private var readByUsers: [User] = []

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
        
        // Swipe container - holds all message content for swipe gesture
        swipeContainerView.translatesAutoresizingMaskIntoConstraints = false
        swipeContainerView.backgroundColor = .clear
        contentView.addSubview(swipeContainerView)
        
        // Reply icon view - appears behind message when swiping
        replyIconView.translatesAutoresizingMaskIntoConstraints = false
        replyIconView.backgroundColor = .clear
        replyIconView.isHidden = true
        contentView.addSubview(replyIconView)
        
        // Reply icon image
        replyIconImageView.translatesAutoresizingMaskIntoConstraints = false
        replyIconImageView.image = UIImage(systemName: "arrowshape.turn.up.left.fill")
        replyIconImageView.tintColor = .systemBlue
        replyIconImageView.contentMode = .scaleAspectFit
        replyIconView.addSubview(replyIconImageView)
        
        // Initialize swipe handler
        swipeHandler = SwipeToReplyHandler()
        swipeHandler?.delegate = self
        
        // Setup pan gesture recognizer
        let panGesture = UIPanGestureRecognizer(target: self, action: #selector(handleSwipeGesture(_:)))
        panGesture.delegate = self
        swipeContainerView.addGestureRecognizer(panGesture)
        panGestureRecognizer = panGesture

        // Reactions container - positioned parallel to message (side by side)
        reactionsContainer.translatesAutoresizingMaskIntoConstraints = false
        reactionsContainer.axis = .horizontal
        reactionsContainer.spacing = 6 // Increased spacing for better multi-emoji display
        reactionsContainer.alignment = .center
        reactionsContainer.distribution = .fill
        reactionsContainer.backgroundColor = .clear
        reactionsContainer.isHidden = true
        // Add to swipeContainerView so it moves with the message during swipe
        swipeContainerView.addSubview(reactionsContainer)
        // Ensure reactions appear in front
        reactionsContainer.layer.zPosition = 1000
        
        // Reply count button
        replyCountButton.translatesAutoresizingMaskIntoConstraints = false
        replyCountButton.setTitleColor(.systemBlue, for: .normal)
        replyCountButton.titleLabel?.font = .systemFont(ofSize: 13, weight: .medium)
        replyCountButton.contentHorizontalAlignment = .leading
        replyCountButton.addTarget(self, action: #selector(replyCountTapped), for: .touchUpInside)
        replyCountButton.isHidden = true
        contentView.addSubview(replyCountButton)
        
        // Thread reply button (for messages that are replies in thread)
        threadReplyButton.translatesAutoresizingMaskIntoConstraints = false
        threadReplyButton.setTitleColor(.systemGray, for: .normal)
        threadReplyButton.titleLabel?.font = .systemFont(ofSize: 12)
        threadReplyButton.contentHorizontalAlignment = .leading
        threadReplyButton.addTarget(self, action: #selector(threadReplyTapped), for: .touchUpInside)
        threadReplyButton.isHidden = true
        contentView.addSubview(threadReplyButton)
        
        // Edited label (for edited messages)
        editedLabel.translatesAutoresizingMaskIntoConstraints = false
        editedLabel.textColor = .systemGray
        editedLabel.font = .systemFont(ofSize: 12)
        editedLabel.text = "Edited"
        editedLabel.isHidden = true
        contentView.addSubview(editedLabel)

        bubbleView.translatesAutoresizingMaskIntoConstraints = false
        bubbleView.layer.cornerRadius = 18
        // Ensure bubble sizes to content - strongly hug content horizontally (shrink to fit label)
        // Bubble should hug content horizontally so short text stays narrow
        bubbleView.setContentHuggingPriority(.required, for: .horizontal)
        bubbleView.setContentCompressionResistancePriority(.required, for: .horizontal)
        bubbleView.setContentHuggingPriority(.defaultLow, for: .vertical)
        bubbleView.setContentCompressionResistancePriority(.required, for: .vertical)
        // Don't clip reactions - they should appear on top
        bubbleView.clipsToBounds = false
        // Add bubbleView to swipeContainerView (not contentView) for swipe gesture
        swipeContainerView.addSubview(bubbleView)
        
        // Dust particle animation view (hidden by default)
        dustParticleView.translatesAutoresizingMaskIntoConstraints = false
        dustParticleView.isHidden = true
        dustParticleView.clipsToBounds = false
        bubbleView.addSubview(dustParticleView)
        NSLayoutConstraint.activate([
            dustParticleView.leadingAnchor.constraint(equalTo: bubbleView.leadingAnchor),
            dustParticleView.trailingAnchor.constraint(equalTo: bubbleView.trailingAnchor),
            dustParticleView.topAnchor.constraint(equalTo: bubbleView.topAnchor),
            dustParticleView.bottomAnchor.constraint(equalTo: bubbleView.bottomAnchor)
        ])

        messageLabel.translatesAutoresizingMaskIntoConstraints = false
        messageLabel.numberOfLines = 0
        messageLabel.font = .systemFont(ofSize: 16)
        // Label hugs content (bubble shrinks to fit), resists compression
        messageLabel.setContentHuggingPriority(.required, for: .vertical)
        messageLabel.setContentCompressionResistancePriority(.required, for: .vertical)
        messageLabel.setContentHuggingPriority(.defaultHigh, for: .horizontal)
        messageLabel.setContentCompressionResistancePriority(.required, for: .horizontal)
        messageLabel.lineBreakMode = .byWordWrapping
        bubbleView.addSubview(messageLabel)
        
        // Reply header container (Instagram-style reply preview)
        // Uses stack views for clean, maintainable layout
        replyHeaderContainer.translatesAutoresizingMaskIntoConstraints = false
        replyHeaderContainer.backgroundColor = UIColor.systemGray6.withAlphaComponent(0.5) // Slightly lighter background
        replyHeaderContainer.isHidden = true
        replyHeaderContainer.isUserInteractionEnabled = true
        replyHeaderContainer.layer.cornerRadius = 8
        replyHeaderContainer.clipsToBounds = true
        let replyHeaderTap = UITapGestureRecognizer(target: self, action: #selector(replyHeaderTapped))
        replyHeaderContainer.addGestureRecognizer(replyHeaderTap)
        bubbleView.addSubview(replyHeaderContainer)
        
        // Vertical stack view for entire reply header
        replyHeaderStackView.translatesAutoresizingMaskIntoConstraints = false
        replyHeaderStackView.axis = .vertical
        replyHeaderStackView.spacing = 0
        replyHeaderStackView.alignment = .fill
        replyHeaderStackView.distribution = .fill
        replyHeaderContainer.addSubview(replyHeaderStackView)
        
        // Horizontal stack: divider + text content
        replyHeaderContentStack.translatesAutoresizingMaskIntoConstraints = false
        replyHeaderContentStack.axis = .horizontal
        replyHeaderContentStack.spacing = 8
        replyHeaderContentStack.alignment = .fill
        replyHeaderContentStack.distribution = .fill
        replyHeaderStackView.addArrangedSubview(replyHeaderContentStack)
        
        // Reply header divider (vertical line on left) - Instagram style
        replyHeaderDivider.translatesAutoresizingMaskIntoConstraints = false
        replyHeaderDivider.backgroundColor = .systemBlue
        replyHeaderDivider.widthAnchor.constraint(equalToConstant: 3).isActive = true
        replyHeaderContentStack.addArrangedSubview(replyHeaderDivider)
        
        // Vertical stack for sender name + preview text
        replyHeaderTextStack.translatesAutoresizingMaskIntoConstraints = false
        replyHeaderTextStack.axis = .vertical
        replyHeaderTextStack.spacing = 2
        replyHeaderTextStack.alignment = .leading
        replyHeaderTextStack.distribution = .fill
        replyHeaderContentStack.addArrangedSubview(replyHeaderTextStack)
        
        // Reply sender name label (conditionally shown)
        replySenderLabel.translatesAutoresizingMaskIntoConstraints = false
        replySenderLabel.font = .systemFont(ofSize: 13, weight: .semibold)
        replySenderLabel.textColor = .label
        replySenderLabel.numberOfLines = 1
        replySenderLabel.isHidden = true // Hidden by default, shown only when needed
        replyHeaderTextStack.addArrangedSubview(replySenderLabel)
        
        // Reply preview text label
        replyPreviewLabel.translatesAutoresizingMaskIntoConstraints = false
        replyPreviewLabel.font = .systemFont(ofSize: 13)
        replyPreviewLabel.textColor = .secondaryLabel
        replyPreviewLabel.numberOfLines = 2 // Allow 2 lines for preview
        replyPreviewLabel.lineBreakMode = .byTruncatingTail
        replyPreviewLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        replyHeaderTextStack.addArrangedSubview(replyPreviewLabel)
        
        // Media image view for photos
        mediaImageView.translatesAutoresizingMaskIntoConstraints = false
        mediaImageView.contentMode = .scaleAspectFit
        mediaImageView.clipsToBounds = true
        mediaImageView.layer.cornerRadius = 12
        mediaImageView.isHidden = true
        mediaImageView.isUserInteractionEnabled = true
        let imageTap = UITapGestureRecognizer(target: self, action: #selector(mediaTapped))
        mediaImageView.addGestureRecognizer(imageTap)
        // Add mediaImageView to swipeContainerView for swipe gesture
        swipeContainerView.addSubview(mediaImageView)
        
        // File container view for documents/files
        fileContainerView.translatesAutoresizingMaskIntoConstraints = false
        fileContainerView.backgroundColor = UIColor.white.withAlphaComponent(0.15)
        fileContainerView.layer.cornerRadius = 10
        fileContainerView.isHidden = true
        fileContainerView.isUserInteractionEnabled = true
        let fileTap = UITapGestureRecognizer(target: self, action: #selector(mediaTapped))
        fileContainerView.addGestureRecognizer(fileTap)
        bubbleView.addSubview(fileContainerView)
        
        // File icon
        fileIconImageView.translatesAutoresizingMaskIntoConstraints = false
        fileIconImageView.contentMode = .scaleAspectFit
        fileIconImageView.tintColor = .label
        fileContainerView.addSubview(fileIconImageView)
        
        // File name label
        fileNameLabel.translatesAutoresizingMaskIntoConstraints = false
        fileNameLabel.font = .systemFont(ofSize: 15, weight: .medium)
        fileNameLabel.numberOfLines = 2
        fileContainerView.addSubview(fileNameLabel)
        
        // File size label
        fileSizeLabel.translatesAutoresizingMaskIntoConstraints = false
        fileSizeLabel.font = .systemFont(ofSize: 12)
        fileSizeLabel.textColor = .secondaryLabel
        fileContainerView.addSubview(fileSizeLabel)
        
        // Seen indicator view (Instagram-style "seen by" for group messages)
        seenIndicatorView.translatesAutoresizingMaskIntoConstraints = false
        seenIndicatorView.isHidden = true
        swipeContainerView.addSubview(seenIndicatorView)
        
        // Sender avatar view (Instagram-style for incoming group messages)
        senderAvatarImageView.translatesAutoresizingMaskIntoConstraints = false
        senderAvatarImageView.contentMode = .scaleAspectFill
        senderAvatarImageView.clipsToBounds = true
        senderAvatarImageView.layer.cornerRadius = 16 // 32pt / 2
        senderAvatarImageView.layer.borderWidth = 1.5
        senderAvatarImageView.layer.borderColor = UIColor.systemBackground.cgColor
        senderAvatarImageView.backgroundColor = .systemGray5
        senderAvatarImageView.isHidden = true
        swipeContainerView.addSubview(senderAvatarImageView)
        
        // Sender avatar initials label (fallback) - positioned behind image
        senderAvatarInitialsLabel.translatesAutoresizingMaskIntoConstraints = false
        senderAvatarInitialsLabel.font = .systemFont(ofSize: 12, weight: .semibold)
        senderAvatarInitialsLabel.textColor = .label
        senderAvatarInitialsLabel.textAlignment = .center
        senderAvatarInitialsLabel.backgroundColor = .systemGray4
        senderAvatarInitialsLabel.layer.cornerRadius = 16
        senderAvatarInitialsLabel.clipsToBounds = true
        senderAvatarImageView.insertSubview(senderAvatarInitialsLabel, at: 0) // Behind image
        
        // Constrain initials label to fill image view
        NSLayoutConstraint.activate([
            senderAvatarInitialsLabel.topAnchor.constraint(equalTo: senderAvatarImageView.topAnchor),
            senderAvatarInitialsLabel.leadingAnchor.constraint(equalTo: senderAvatarImageView.leadingAnchor),
            senderAvatarInitialsLabel.trailingAnchor.constraint(equalTo: senderAvatarImageView.trailingAnchor),
            senderAvatarInitialsLabel.bottomAnchor.constraint(equalTo: senderAvatarImageView.bottomAnchor)
        ])

        // Bubble constraints now relative to swipeContainerView (not contentView)
        leadingConstraint = bubbleView.leadingAnchor.constraint(equalTo: swipeContainerView.leadingAnchor, constant: 16)
        trailingConstraint = bubbleView.trailingAnchor.constraint(equalTo: swipeContainerView.trailingAnchor, constant: -16)
        
        // Sender avatar constraints
        senderAvatarWidthConstraint = senderAvatarImageView.widthAnchor.constraint(equalToConstant: 32)
        senderAvatarHeightConstraint = senderAvatarImageView.heightAnchor.constraint(equalToConstant: 32)
        senderAvatarLeadingConstraint = senderAvatarImageView.leadingAnchor.constraint(equalTo: swipeContainerView.leadingAnchor, constant: 16)
        senderAvatarCenterYConstraint = senderAvatarImageView.centerYAnchor.constraint(equalTo: bubbleView.centerYAnchor)
        
        // Bubble leading constraints - with and without avatar (for incoming group messages)
        bubbleLeadingWithAvatarConstraint = bubbleView.leadingAnchor.constraint(equalTo: senderAvatarImageView.trailingAnchor, constant: 8)
        bubbleLeadingWithoutAvatarConstraint = bubbleView.leadingAnchor.constraint(equalTo: swipeContainerView.leadingAnchor, constant: 16)
        
        // Reactions container constraints
        // For group chats: Instagram-style (floating over bubble, bottom-right)
        // For 1-on-1 chats: Parallel to message (existing behavior)
        // Will be updated in configure() based on receiverType
        reactionsLeadingConstraint = reactionsContainer.leadingAnchor.constraint(equalTo: bubbleView.trailingAnchor, constant: 4)
        reactionsTrailingConstraint = reactionsContainer.trailingAnchor.constraint(equalTo: bubbleView.leadingAnchor, constant: -4)
        
        // Note: Instagram-style bottom/trailing constraints will be added dynamically in configure()
        // to avoid conflicts with parallel positioning
        
        // Additional constraints for media images (created dynamically when needed)
        reactionsLeadingToImageConstraint = nil
        reactionsTrailingToImageConstraint = nil
        
        // Height constraint for reactions container (will be set to 0 when hidden)
        reactionsHeightConstraint = reactionsContainer.heightAnchor.constraint(equalToConstant: 0)
        reactionsHeightConstraint.priority = UILayoutPriority(999)
        
        // Reply button height constraint (required)
        let replyButtonHeight = replyCountButton.heightAnchor.constraint(equalToConstant: 24)
        replyButtonHeight.priority = UILayoutPriority(1000)

        // Swipe container constraints - fills contentView
        NSLayoutConstraint.activate([
            swipeContainerView.topAnchor.constraint(equalTo: contentView.topAnchor),
            swipeContainerView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            swipeContainerView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
            swipeContainerView.bottomAnchor.constraint(equalTo: contentView.bottomAnchor),
            
            // Reply icon - centered vertically, positioned dynamically based on message direction
            // Will be updated in configure() based on isOutgoing
            replyIconView.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
            replyIconView.widthAnchor.constraint(equalToConstant: 40),
            replyIconView.heightAnchor.constraint(equalToConstant: 40),
            
            // Reply icon image - centered in icon view
            replyIconImageView.centerXAnchor.constraint(equalTo: replyIconView.centerXAnchor),
            replyIconImageView.centerYAnchor.constraint(equalTo: replyIconView.centerYAnchor),
            replyIconImageView.widthAnchor.constraint(equalToConstant: 24),
            replyIconImageView.heightAnchor.constraint(equalToConstant: 24)
        ])
        
        // Reply icon position constraints (will be set dynamically based on message direction)
        replyIconLeadingConstraint = replyIconView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 20)
        replyIconTrailingConstraint = replyIconView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -20)
        // Initially inactive - will be activated in configure() based on isOutgoing
        replyIconLeadingConstraint?.isActive = false
        replyIconTrailingConstraint?.isActive = false
        
        NSLayoutConstraint.activate([
            // Bubble view - positioned at top, let content determine size
            // Now inside swipeContainerView instead of contentView
            bubbleView.topAnchor.constraint(equalTo: swipeContainerView.topAnchor, constant: 4),
            // Text messages: max 75% width, bubble will size to label's content (label determines width)
            bubbleView.widthAnchor.constraint(lessThanOrEqualTo: swipeContainerView.widthAnchor, multiplier: 0.75),
            {
                let c = bubbleView.widthAnchor.constraint(greaterThanOrEqualToConstant: 36)
                c.priority = UILayoutPriority(999)
                bubbleMinWidthConstraint = c
                return c
            }(),
            
            // Reactions container - positioned parallel to message (bubble/image/file)
            // Center Y will be set dynamically based on message type
            // For text/file: centerY with bubbleView
            // For image: centerY with mediaImageView
            // Will be set dynamically based on isOutgoing
            reactionsHeightConstraint,
            
            // Reply count button - positioned below bubble (reactions are now inside bubble)
            replyCountButton.topAnchor.constraint(equalTo: bubbleView.bottomAnchor, constant: 4),
            replyCountButton.leadingAnchor.constraint(equalTo: bubbleView.leadingAnchor, constant: 12),
            replyButtonHeight,
            
            // Thread reply button - positioned below reply count button (or bubble if no reply count)
            // Will be set dynamically based on what's visible
            threadReplyButton.leadingAnchor.constraint(equalTo: bubbleView.leadingAnchor, constant: 12),
            threadReplyButton.heightAnchor.constraint(equalToConstant: 18),
            
            // Edited label - positioned below thread reply button (or reply count/bubble)
            // Will be set dynamically based on what's visible
            editedLabel.leadingAnchor.constraint(equalTo: bubbleView.leadingAnchor, constant: 12),
            editedLabel.heightAnchor.constraint(equalToConstant: 18),
            
            // Reply header container - positioned at top of bubble, full width
            replyHeaderContainer.topAnchor.constraint(equalTo: bubbleView.topAnchor, constant: 8),
            replyHeaderContainer.leadingAnchor.constraint(equalTo: bubbleView.leadingAnchor, constant: 8),
            replyHeaderContainer.trailingAnchor.constraint(equalTo: bubbleView.trailingAnchor, constant: -8),
            
            // Reply header stack view - fills container with padding
            replyHeaderStackView.topAnchor.constraint(equalTo: replyHeaderContainer.topAnchor, constant: 6),
            replyHeaderStackView.leadingAnchor.constraint(equalTo: replyHeaderContainer.leadingAnchor, constant: 4),
            replyHeaderStackView.trailingAnchor.constraint(equalTo: replyHeaderContainer.trailingAnchor, constant: -4),
            replyHeaderStackView.bottomAnchor.constraint(equalTo: replyHeaderContainer.bottomAnchor, constant: -6),
            
            // Message label - equal padding on all sides (top/bottom via dedicated constraints)
            messageLabel.leadingAnchor.constraint(equalTo: bubbleView.leadingAnchor, constant: 10),
            messageLabel.trailingAnchor.constraint(equalTo: bubbleView.trailingAnchor, constant: -10),
            
            // Media image view constraints (positioned at top, will be adjusted based on message type)
            mediaImageView.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 4),
            // Max width constraint - images should not exceed 75% of screen width (like Telegram/Instagram)
            mediaImageView.widthAnchor.constraint(lessThanOrEqualTo: contentView.widthAnchor, multiplier: 0.75),
            // Max height constraint - reasonable limit for very tall images
            mediaImageView.heightAnchor.constraint(lessThanOrEqualToConstant: 400),
            // Min size constraints for images
            mediaImageView.widthAnchor.constraint(greaterThanOrEqualToConstant: 100),
            mediaImageView.heightAnchor.constraint(greaterThanOrEqualToConstant: 100)
        ])
        
        // Store message label constraints to toggle between text and image caption
        messageLabelTopToBubbleConstraint = messageLabel.topAnchor.constraint(equalTo: bubbleView.topAnchor, constant: 10)
        messageLabelTopToImageConstraint = messageLabel.topAnchor.constraint(equalTo: mediaImageView.bottomAnchor, constant: 10)
        messageLabelTopToReplyHeaderConstraint = messageLabel.topAnchor.constraint(equalTo: replyHeaderContainer.bottomAnchor, constant: 8)
        messageLabelBottomToBubbleConstraint = messageLabel.bottomAnchor.constraint(equalTo: bubbleView.bottomAnchor, constant: -10)
        
        // Default for text: label pinned to bubble
        messageLabelTopToBubbleConstraint.isActive = true
        messageLabelBottomToBubbleConstraint.isActive = true
        messageLabelTopToImageConstraint.isActive = false
        
        // Store thread reply and edited label top constraints (will be toggled based on what's visible)
        threadReplyTopToReplyCountConstraint = threadReplyButton.topAnchor.constraint(equalTo: replyCountButton.bottomAnchor, constant: 2)
        threadReplyTopToBubbleConstraint = threadReplyButton.topAnchor.constraint(equalTo: bubbleView.bottomAnchor, constant: 2)
        editedLabelTopToThreadReplyConstraint = editedLabel.topAnchor.constraint(equalTo: threadReplyButton.bottomAnchor, constant: 2)
        editedLabelTopToReplyCountConstraint = editedLabel.topAnchor.constraint(equalTo: replyCountButton.bottomAnchor, constant: 2)
        editedLabelTopToBubbleConstraint = editedLabel.topAnchor.constraint(equalTo: bubbleView.bottomAnchor, constant: 2)
        
        // Initially inactive
        threadReplyTopToReplyCountConstraint.isActive = false
        threadReplyTopToBubbleConstraint.isActive = false
        editedLabelTopToThreadReplyConstraint.isActive = false
        editedLabelTopToReplyCountConstraint.isActive = false
        editedLabelTopToBubbleConstraint.isActive = false
        
        // Store media image view leading/trailing constraints (will be adjusted based on message type)
        // These will be created dynamically in configureMediaMessage - don't set initial constraints here
        // to avoid conflicts with width constraints
        
        // File container constraints - consistent sizing like Telegram/Instagram
        // File container constraints (inactive by default; only activated for file messages)
        fileContainerTopConstraint = fileContainerView.topAnchor.constraint(equalTo: bubbleView.topAnchor, constant: 8)
        fileContainerLeadingConstraint = fileContainerView.leadingAnchor.constraint(equalTo: bubbleView.leadingAnchor, constant: 8)
        fileContainerTrailingConstraint = fileContainerView.trailingAnchor.constraint(equalTo: bubbleView.trailingAnchor, constant: -8)
        fileContainerBottomConstraint = fileContainerView.bottomAnchor.constraint(equalTo: bubbleView.bottomAnchor, constant: -8)
        fileContainerHeightConstraint = fileContainerView.heightAnchor.constraint(equalToConstant: 70)
        fileContainerTopConstraint?.isActive = false
        fileContainerBottomConstraint?.isActive = false
        fileContainerLeadingConstraint?.isActive = false
        fileContainerTrailingConstraint?.isActive = false
        fileContainerHeightConstraint?.isActive = false
        
        NSLayoutConstraint.activate([
            // File icon
            fileIconImageView.leadingAnchor.constraint(equalTo: fileContainerView.leadingAnchor, constant: 12),
            fileIconImageView.centerYAnchor.constraint(equalTo: fileContainerView.centerYAnchor),
            fileIconImageView.widthAnchor.constraint(equalToConstant: 40),
            fileIconImageView.heightAnchor.constraint(equalToConstant: 40),
            
            // File name
            fileNameLabel.leadingAnchor.constraint(equalTo: fileIconImageView.trailingAnchor, constant: 12),
            fileNameLabel.trailingAnchor.constraint(equalTo: fileContainerView.trailingAnchor, constant: -12),
            fileNameLabel.topAnchor.constraint(equalTo: fileContainerView.topAnchor, constant: 12),
            
            // File size
            fileSizeLabel.leadingAnchor.constraint(equalTo: fileIconImageView.trailingAnchor, constant: 12),
            fileSizeLabel.trailingAnchor.constraint(equalTo: fileContainerView.trailingAnchor, constant: -12),
            fileSizeLabel.topAnchor.constraint(equalTo: fileNameLabel.bottomAnchor, constant: 4),
            fileSizeLabel.bottomAnchor.constraint(lessThanOrEqualTo: fileContainerView.bottomAnchor, constant: -12)
        ])
        
        // Create bottom constraints that can be toggled (Instagram/Telegram style - consistent spacing)
        // Use lower priority to avoid conflicts during initial layout
        // Constraints now relative to swipeContainerView (which is inside contentView)
        replyButtonBottomConstraint = replyCountButton.bottomAnchor.constraint(equalTo: swipeContainerView.bottomAnchor, constant: -4)
        bubbleBottomConstraint = bubbleView.bottomAnchor.constraint(equalTo: swipeContainerView.bottomAnchor, constant: -4)
        // Reactions are parallel to bubble, so they don't affect bottom constraint - use bubble bottom
        reactionsBottomConstraint = bubbleView.bottomAnchor.constraint(equalTo: swipeContainerView.bottomAnchor, constant: -4)
        
        // Bottom constraints for thread reply and edited indicators
        // Constraints now relative to swipeContainerView
        threadReplyBottomConstraint = threadReplyButton.bottomAnchor.constraint(equalTo: swipeContainerView.bottomAnchor, constant: -4)
        editedLabelBottomConstraint = editedLabel.bottomAnchor.constraint(equalTo: swipeContainerView.bottomAnchor, constant: -4)
        threadReplyBottomConstraint.priority = UILayoutPriority(999)
        editedLabelBottomConstraint.priority = UILayoutPriority(999)
        
        // Seen indicator constraints - positioned below edited label, thread reply, reply count, or bubble
        seenIndicatorTopToEditedConstraint = seenIndicatorView.topAnchor.constraint(equalTo: editedLabel.bottomAnchor, constant: 4)
        seenIndicatorTopToThreadReplyConstraint = seenIndicatorView.topAnchor.constraint(equalTo: threadReplyButton.bottomAnchor, constant: 4)
        seenIndicatorTopToReplyCountConstraint = seenIndicatorView.topAnchor.constraint(equalTo: replyCountButton.bottomAnchor, constant: 4)
        seenIndicatorTopToBubbleConstraint = seenIndicatorView.topAnchor.constraint(equalTo: bubbleView.bottomAnchor, constant: 4)
        seenIndicatorBottomConstraint = seenIndicatorView.bottomAnchor.constraint(equalTo: swipeContainerView.bottomAnchor, constant: -4)
        
        // Initially inactive
        seenIndicatorTopToEditedConstraint.isActive = false
        seenIndicatorTopToThreadReplyConstraint.isActive = false
        seenIndicatorTopToReplyCountConstraint.isActive = false
        seenIndicatorTopToBubbleConstraint.isActive = false
        seenIndicatorBottomConstraint.isActive = false
        
        // Seen indicator trailing constraint (aligned to trailing edge for outgoing messages)
        NSLayoutConstraint.activate([
            seenIndicatorView.trailingAnchor.constraint(equalTo: swipeContainerView.trailingAnchor, constant: -16)
        ])
        
        // Set priorities - use high priority but not required to allow flexibility
        replyButtonBottomConstraint.priority = UILayoutPriority(999)
        bubbleBottomConstraint.priority = UILayoutPriority(999)
        reactionsBottomConstraint.priority = UILayoutPriority(999)
        seenIndicatorBottomConstraint.priority = UILayoutPriority(999)
        
        // Initially use bubble bottom constraint (when reply button is hidden)
        bubbleBottomConstraint.isActive = true
        threadReplyBottomConstraint.isActive = false
        editedLabelBottomConstraint.isActive = false
        
        // Add long press gesture
        let longPress = UILongPressGestureRecognizer(target: self, action: #selector(handleLongPress(_:)))
        longPress.minimumPressDuration = 0.5
        contentView.addGestureRecognizer(longPress)
    }
    
    @objc private func replyCountTapped() {
        guard let message = message else { return }
        onReplyCountTap?(message)
    }
    
    @objc private func replyHeaderTapped() {
        guard let message = message,
              let quotedMessage = message.quotedMessage else { return }
        // Callback to scroll to original message
        onReplyHeaderTap?(quotedMessage)
    }
    
    /// Configures the reply header if the message is a reply
    /// This must be called AFTER message type configuration (text/media/file)
    /// Uses stack views for clean, Instagram-style layout
    private func configureReplyHeader() {
        guard let message = message,
              let quotedMessage = message.quotedMessage else {
            // Not a reply - hide header completely
            replyHeaderContainer.isHidden = true
            replySenderLabel.isHidden = true
            messageLabelTopToReplyHeaderConstraint.isActive = false
            // Ensure bubble constraint is active if not already set by message type
            if !messageLabelTopToBubbleConstraint.isActive {
                messageLabelTopToBubbleConstraint.isActive = true
            }
            return
        }
        
        // Show reply header
        replyHeaderContainer.isHidden = false
        
        // Get current user ID to determine if we should show sender name
        let currentUserId = CometChat.getLoggedInUser()?.uid
        let quotedSenderId = quotedMessage.sender?.uid
        
        // Sender name logic (Instagram rules):
        // - For outgoing messages: NEVER show own name
        // - For incoming messages: Show sender name ONLY if replying to someone else
        let shouldShowSenderName: Bool
        if isOutgoing {
            // Outgoing: Never show own name (we're replying to someone else)
            shouldShowSenderName = false
        } else {
            // Incoming: Show sender name only if replying to a different user
            shouldShowSenderName = (quotedSenderId != nil) && (quotedSenderId != currentUserId)
        }
        
        // Configure sender name
        if shouldShowSenderName {
            let senderName = quotedMessage.sender?.name ?? quotedMessage.sender?.uid ?? "Unknown"
            replySenderLabel.text = senderName
            replySenderLabel.isHidden = false
        } else {
            replySenderLabel.isHidden = true
        }
        
        // Configure preview text based on message type
        let previewText: String
        if let textMessage = quotedMessage as? TextMessage {
            previewText = textMessage.text
        } else if let mediaMessage = quotedMessage as? MediaMessage {
            // Check message type to distinguish files from images
            if mediaMessage.messageType == .file {
                previewText = "File"
            } else {
                previewText = "Photo"
            }
        } else {
            previewText = "Message"
        }
        
        // Set preview text (stack view will handle truncation with numberOfLines)
        replyPreviewLabel.text = previewText
        
        // Update message label constraint to position it below reply header
        // Deactivate bubble constraint first to avoid conflicts
        messageLabelTopToBubbleConstraint.isActive = false
        messageLabelTopToReplyHeaderConstraint.isActive = true
    }
    
    @objc private func threadReplyTapped() {
        guard let message = message else { return }
        onThreadReplyTap?(message)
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
            let hasThreadReply = !threadReplyButton.isHidden
            let hasEdited = !editedLabel.isHidden
            let hasSeenIndicator = !seenIndicatorView.isHidden
            updateBottomConstraints(hasReactions: hasReactions, hasReplyCount: true, hasThreadReply: hasThreadReply, hasEdited: hasEdited, hasSeenIndicator: hasSeenIndicator)
            
            // Update thread reply and edited label positions if visible
            if hasThreadReply, let message = message {
                updateThreadReplyIndicator(message: message)
            }
            if hasEdited, let message = message {
                updateEditedIndicator(message: message)
            }
        } else {
            replyCountButton.isHidden = true
            
            // Update bottom constraints
            let hasThreadReply = !threadReplyButton.isHidden
            let hasEdited = !editedLabel.isHidden
            let hasSeenIndicator = !seenIndicatorView.isHidden
            updateBottomConstraints(hasReactions: hasReactions, hasReplyCount: false, hasThreadReply: hasThreadReply, hasEdited: hasEdited, hasSeenIndicator: hasSeenIndicator)
            
            // Update thread reply and edited label positions if visible
            if hasThreadReply, let message = message {
                updateThreadReplyIndicator(message: message)
            }
            if hasEdited, let message = message {
                updateEditedIndicator(message: message)
            }
        }
    }
    
    @objc private func handleLongPress(_ gesture: UILongPressGestureRecognizer) {
        guard gesture.state == .began, let message = message else { return }
        onLongPress?(message)
    }
    
    func highlightMessage() {
        // Prominent highlight effect with refined border width
        UIView.animate(withDuration: 0.3, delay: 0, usingSpringWithDamping: 0.6, initialSpringVelocity: 0.8, options: .curveEaseOut) {
            // Refined border width for a nicer look
            self.bubbleView.layer.borderWidth = 2.5
            self.bubbleView.layer.borderColor = UIColor.systemBlue.cgColor
            // Larger scale for prominence
            self.bubbleView.transform = CGAffineTransform(scaleX: 1.08, y: 1.08)
            // Strong shadow for extra prominence
            self.bubbleView.layer.shadowColor = UIColor.systemBlue.cgColor
            self.bubbleView.layer.shadowOffset = CGSize(width: 0, height: 6)
            self.bubbleView.layer.shadowRadius = 16
            self.bubbleView.layer.shadowOpacity = 0.9
            // Ensure full opacity
            self.bubbleView.alpha = 1.0
            // Bring to front
            self.contentView.superview?.bringSubviewToFront(self.contentView)
        }
    }
    
    func unhighlightMessage() {
        // Remove highlight effect smoothly
        UIView.animate(withDuration: 0.3, delay: 0, usingSpringWithDamping: 0.8, initialSpringVelocity: 0.3, options: .curveEaseOut) {
            self.bubbleView.layer.borderWidth = 0
            self.bubbleView.layer.borderColor = nil
            self.bubbleView.transform = .identity
            self.bubbleView.layer.shadowOpacity = 0
            self.bubbleView.alpha = 1.0
        }
    }
    
    private func updateReactions() {
        // Clear existing reaction views
        reactionsContainer.arrangedSubviews.forEach { $0.removeFromSuperview() }
        
        guard let message = message else {
            reactionsContainer.isHidden = true
            reactionsHeightConstraint.constant = 0
            // Update bottom constraints when reactions are hidden
            let hasReplyCount = !replyCountButton.isHidden
            let hasThreadReply = !threadReplyButton.isHidden
            let hasEdited = !editedLabel.isHidden
            let hasSeenIndicator = !seenIndicatorView.isHidden
            updateBottomConstraints(hasReactions: false, hasReplyCount: hasReplyCount, hasThreadReply: hasThreadReply, hasEdited: hasEdited, hasSeenIndicator: hasSeenIndicator)
            return
        }
        
        // Get reaction counts from message
        let reactionCounts = message.reactions
        
        // If no reactions, hide the container
        guard !reactionCounts.isEmpty else {
            reactionsContainer.isHidden = true
            reactionsHeightConstraint.constant = 0
            // Update bottom constraints when reactions are hidden
            let hasReplyCount = !replyCountButton.isHidden
            let hasThreadReply = !threadReplyButton.isHidden
            let hasEdited = !editedLabel.isHidden
            let hasSeenIndicator = !seenIndicatorView.isHidden
            updateBottomConstraints(hasReactions: false, hasReplyCount: hasReplyCount, hasThreadReply: hasThreadReply, hasEdited: hasEdited, hasSeenIndicator: hasSeenIndicator)
            return
        }
        
        reactionsContainer.isHidden = false
        reactionsHeightConstraint.constant = 24 // Height for reactions (emoji + padding)
        reactionsHeightConstraint.priority = UILayoutPriority(999) // Required when visible
        
        // Display logic: Max 2 emojis visible
        // - If same emoji: show single emoji with count
        // - If 2 different emojis: show both
        // - If more than 2: show first 2 + count of remaining
        let uniqueReactions = reactionCounts
        let maxVisible = 2
        
        if uniqueReactions.count <= maxVisible {
            // Show all reactions (1 or 2 emojis)
            for reaction in uniqueReactions {
                let reactionView = createReactionView(
                    emoji: reaction.reaction,
                    count: reaction.count,
                    reactedByMe: reaction.reactedByMe
                )
                reactionsContainer.addArrangedSubview(reactionView)
            }
        } else {
            // More than 2 reactions: show first 2 + count of remaining
            for reaction in uniqueReactions.prefix(maxVisible) {
                let reactionView = createReactionView(
                    emoji: reaction.reaction,
                    count: reaction.count,
                    reactedByMe: reaction.reactedByMe
                )
                reactionsContainer.addArrangedSubview(reactionView)
            }
            
            // Add count label for remaining reactions (total count of all remaining emojis)
            let remainingReactions = Array(uniqueReactions.suffix(uniqueReactions.count - maxVisible))
            let totalRemainingCount = remainingReactions.reduce(0) { $0 + $1.count }
            
            let countLabel = UILabel()
            countLabel.text = "+\(totalRemainingCount)"
            countLabel.font = .systemFont(ofSize: 14, weight: .medium)
            countLabel.textColor = .secondaryLabel
            countLabel.textAlignment = .center
            countLabel.translatesAutoresizingMaskIntoConstraints = false
            reactionsContainer.addArrangedSubview(countLabel)
            
            NSLayoutConstraint.activate([
                countLabel.widthAnchor.constraint(greaterThanOrEqualToConstant: 20),
                countLabel.heightAnchor.constraint(equalToConstant: 20)
            ])
        }
        
            // Update bottom constraints when reactions are shown
            let hasReplyCount = !replyCountButton.isHidden
            let hasThreadReply = !threadReplyButton.isHidden
            let hasEdited = !editedLabel.isHidden
            let hasSeenIndicator = !seenIndicatorView.isHidden
            updateBottomConstraints(hasReactions: true, hasReplyCount: hasReplyCount, hasThreadReply: hasThreadReply, hasEdited: hasEdited, hasSeenIndicator: hasSeenIndicator)
    }
    
    @objc private func reactionTapped() {
        guard let message = message else { return }
        // Use the same reaction info handler for consistency
        showReactionInfo(for: message)
    }
    
    @objc private func mediaTapped() {
        guard let message = message else { return }
        onMediaTap?(message)
    }
    
    private func updateBottomConstraints(hasReactions: Bool, hasReplyCount: Bool, hasThreadReply: Bool = false, hasEdited: Bool = false, hasSeenIndicator: Bool = false) {
        // Deactivate all bottom constraints first
        bubbleBottomConstraint.isActive = false
        reactionsBottomConstraint.isActive = false
        replyButtonBottomConstraint.isActive = false
        threadReplyBottomConstraint.isActive = false
        editedLabelBottomConstraint.isActive = false
        seenIndicatorBottomConstraint.isActive = false
        
        // Activate the appropriate bottom constraint based on what's visible
        // Priority: seen indicator > edited > thread reply > reply count > reactions > bubble
        if hasSeenIndicator {
            // Seen indicator is visible - use it as bottom anchor
            seenIndicatorBottomConstraint.isActive = true
        } else if hasEdited {
            // Edited label is visible - use it as bottom anchor
            editedLabelBottomConstraint.isActive = true
        } else if hasThreadReply {
            // Thread reply button is visible - use it as bottom anchor
            threadReplyBottomConstraint.isActive = true
        } else if hasReplyCount {
            // Reply count is visible - use it as bottom anchor
            replyButtonBottomConstraint.isActive = true
        } else if hasReactions {
            // Reactions are visible but parallel - use bubble as bottom anchor (reactions don't affect height)
            bubbleBottomConstraint.isActive = true
        } else {
            // Only bubble is visible - use bubble as bottom anchor
            bubbleBottomConstraint.isActive = true
        }
    }
    
    private func updateSenderAvatar() {
        // Only show for incoming group messages
        guard receiverType == .group,
              !isOutgoing,
              let message = message,
              let sender = message.sender else {
            senderAvatarImageView.isHidden = true
            senderAvatarInitialsLabel.isHidden = true
            // Use standard leading constraint (no avatar)
            bubbleLeadingWithAvatarConstraint?.isActive = false
            bubbleLeadingWithoutAvatarConstraint?.isActive = false
            leadingConstraint.isActive = !isOutgoing
            return
        }
        
        // Show sender avatar
        senderAvatarImageView.isHidden = false
        
        // Update bubble leading constraint to account for avatar
        leadingConstraint.isActive = false // Disable standard leading when avatar is shown
        bubbleLeadingWithoutAvatarConstraint?.isActive = false
        bubbleLeadingWithAvatarConstraint?.isActive = true
        
        // Always set initials first (as fallback)
        let initials = String((sender.name?.prefix(1) ?? sender.uid?.prefix(1) ?? "?").uppercased())
        senderAvatarInitialsLabel.text = initials
        senderAvatarInitialsLabel.isHidden = false
        
        // Load avatar image if available - use whatever URL comes from server
        if let avatarUrl = sender.avatar, !avatarUrl.isEmpty {
            loadSenderAvatarImage(from: avatarUrl)
        } else {
            // No avatar URL - show initials only
            senderAvatarImageView.image = nil
            senderAvatarInitialsLabel.isHidden = false
        }
        
        // Ensure avatar constraints are active
        senderAvatarWidthConstraint?.isActive = true
        senderAvatarHeightConstraint?.isActive = true
        senderAvatarLeadingConstraint?.isActive = true
        senderAvatarCenterYConstraint?.isActive = true
    }
    
    private func loadSenderAvatarImage(from urlString: String) {
        guard let url = URL(string: urlString) else {
            // If URL is invalid, show initials
            if let message = message, let sender = message.sender {
                let initials = String((sender.name?.prefix(1) ?? sender.uid?.prefix(1) ?? "?").uppercased())
                senderAvatarInitialsLabel.text = initials
                senderAvatarInitialsLabel.isHidden = false
            }
            return
        }
        
        // Reset to show initials while loading
        senderAvatarImageView.image = nil
        senderAvatarInitialsLabel.isHidden = false
        
        // Simple async image loading
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            if let data = try? Data(contentsOf: url),
               let image = UIImage(data: data) {
                DispatchQueue.main.async {
                    // Set image on main thread
                    self?.senderAvatarImageView.image = image
                    // Hide initials only if image loaded successfully
                    if self?.senderAvatarImageView.image != nil {
                        self?.senderAvatarInitialsLabel.isHidden = true
                    }
                }
            } else {
                // Image load failed - ensure initials are visible
                DispatchQueue.main.async {
                    self?.senderAvatarInitialsLabel.isHidden = false
                }
            }
        }
    }
    
    private func updateSeenIndicator() {
        // Only show for group chats, outgoing messages, and latest outgoing message
        guard receiverType == .group,
              isOutgoing,
              isLatestOutgoingMessage else {
            seenIndicatorView.isHidden = true
            seenIndicatorView.reset()
            updateSeenIndicatorConstraints(hasSeenIndicator: false)
            return
        }
        
        // Check if we have any read receipts
        guard !readByUsers.isEmpty else {
            // No read receipts yet - hide indicator
            seenIndicatorView.isHidden = true
            seenIndicatorView.reset()
            updateSeenIndicatorConstraints(hasSeenIndicator: false)
            return
        }
        
        // Configure seen indicator with read receipts
        // configure() will filter out the sender and show avatars if there are other users
        let currentUserId = CometChat.getLoggedInUser()?.uid
        seenIndicatorView.configure(readByUsers: readByUsers, currentUserId: currentUserId)
        
        // Update visibility and constraints based on actual state after configure()
        // configure() sets isHidden = true if no filtered users remain
        let hasSeenIndicator = !seenIndicatorView.isHidden
        updateSeenIndicatorConstraints(hasSeenIndicator: hasSeenIndicator)
        
        // Debug logging
        print("🔍 [SeenIndicator] updateSeenIndicator - messageId: \(message?.id ?? 0), readByCount: \(readByUsers.count), hasSeenIndicator: \(hasSeenIndicator), isHidden: \(seenIndicatorView.isHidden)")
    }
    
    private func updateSeenIndicatorConstraints(hasSeenIndicator: Bool) {
        // Deactivate all top constraints for seen indicator
        seenIndicatorTopToEditedConstraint.isActive = false
        seenIndicatorTopToThreadReplyConstraint.isActive = false
        seenIndicatorTopToReplyCountConstraint.isActive = false
        seenIndicatorTopToBubbleConstraint.isActive = false
        
        if hasSeenIndicator {
            // Determine which element the seen indicator should be positioned below
            // Priority: edited > thread reply > reply count > bubble
            if !editedLabel.isHidden {
                seenIndicatorTopToEditedConstraint.isActive = true
            } else if !threadReplyButton.isHidden {
                seenIndicatorTopToThreadReplyConstraint.isActive = true
            } else if !replyCountButton.isHidden {
                seenIndicatorTopToReplyCountConstraint.isActive = true
            } else {
                seenIndicatorTopToBubbleConstraint.isActive = true
            }
        }
        
        // Update bottom constraints to account for seen indicator
        let hasReactions = !reactionsContainer.isHidden && reactionsContainer.arrangedSubviews.count > 0
        let hasReplyCount = !replyCountButton.isHidden
        let hasThreadReply = !threadReplyButton.isHidden
        let hasEdited = !editedLabel.isHidden
        updateBottomConstraints(hasReactions: hasReactions, hasReplyCount: hasReplyCount, hasThreadReply: hasThreadReply, hasEdited: hasEdited, hasSeenIndicator: hasSeenIndicator)
    }
    
    private func updateThreadReplyIndicator(message: BaseMessage) {
        // Check if message is a reply in thread (has parentMessageId)
        if message.parentMessageId > 0 {
            threadReplyButton.isHidden = false
            threadReplyButton.setTitle("View thread", for: .normal)
            
            // Set top constraint based on what's above
            threadReplyTopToReplyCountConstraint.isActive = false
            threadReplyTopToBubbleConstraint.isActive = false
            
            if !replyCountButton.isHidden {
                threadReplyTopToReplyCountConstraint.isActive = true
            } else {
                threadReplyTopToBubbleConstraint.isActive = true
            }
            
            // Update bottom constraints to account for thread reply
            let hasReactions = !reactionsContainer.isHidden && reactionsContainer.arrangedSubviews.count > 0
            let hasReplyCount = !replyCountButton.isHidden
            updateBottomConstraints(hasReactions: hasReactions, hasReplyCount: hasReplyCount, hasThreadReply: true, hasEdited: !editedLabel.isHidden)
        } else {
            threadReplyButton.isHidden = true
            threadReplyTopToReplyCountConstraint.isActive = false
            threadReplyTopToBubbleConstraint.isActive = false
        }
    }
    
    private func updateEditedIndicator(message: BaseMessage) {
        // Check if message was edited (has editedAt > 0)
        if message.editedAt > 0 {
            editedLabel.isHidden = false
            
            // Set top constraint based on what's above (priority: thread reply > reply count > bubble)
            editedLabelTopToThreadReplyConstraint.isActive = false
            editedLabelTopToReplyCountConstraint.isActive = false
            editedLabelTopToBubbleConstraint.isActive = false
            
            if !threadReplyButton.isHidden {
                editedLabelTopToThreadReplyConstraint.isActive = true
            } else if !replyCountButton.isHidden {
                editedLabelTopToReplyCountConstraint.isActive = true
            } else {
                editedLabelTopToBubbleConstraint.isActive = true
            }
            
            // Update bottom constraints to account for edited label
            let hasReactions = !reactionsContainer.isHidden && reactionsContainer.arrangedSubviews.count > 0
            let hasReplyCount = !replyCountButton.isHidden
            let hasThreadReply = !threadReplyButton.isHidden
            updateBottomConstraints(hasReactions: hasReactions, hasReplyCount: hasReplyCount, hasThreadReply: hasThreadReply, hasEdited: true)
        } else {
            editedLabel.isHidden = true
            editedLabelTopToThreadReplyConstraint.isActive = false
            editedLabelTopToReplyCountConstraint.isActive = false
            editedLabelTopToBubbleConstraint.isActive = false
            
            // Update bottom constraints without edited label
            let hasReactions = !reactionsContainer.isHidden && reactionsContainer.arrangedSubviews.count > 0
            let hasReplyCount = !replyCountButton.isHidden
            let hasThreadReply = !threadReplyButton.isHidden
            updateBottomConstraints(hasReactions: hasReactions, hasReplyCount: hasReplyCount, hasThreadReply: hasThreadReply, hasEdited: false)
        }
    }
    
    private func createReactionView(emoji: String, count: Int, reactedByMe: Bool) -> UIView {
        // For group chats, use Instagram-style reaction bubble
        if receiverType == .group {
            let bubbleView = ReactionBubbleView()
            let currentUserId = CometChat.getLoggedInUser()?.uid
            
            // Get users who reacted (CometChat doesn't provide this directly in reaction count)
            // For now, we'll show the emoji and count
            // In production, you'd fetch the user list via API
            let reactedByUsers: [User] = [] // TODO: Fetch from CometChat API if available
            
            bubbleView.configure(
                emoji: emoji,
                reactedByUsers: reactedByUsers,
                totalCount: count,
                currentUserId: currentUserId
            )
            
            // Add tap gesture to show reaction info
            let tapGesture = UITapGestureRecognizer(target: self, action: #selector(reactionBubbleTapped))
            bubbleView.addGestureRecognizer(tapGesture)
            bubbleView.isUserInteractionEnabled = true
            
            // Animate appearance
            bubbleView.animateBubbleAppearance()
            
            return bubbleView
        } else {
            // For 1-on-1 chats, use simple emoji label
            let emojiLabel = UILabel()
            emojiLabel.text = emoji
            emojiLabel.font = .systemFont(ofSize: 16)
            emojiLabel.textAlignment = .center
            emojiLabel.translatesAutoresizingMaskIntoConstraints = false
            
            // Add tap gesture to show reaction info (same as group chats)
            let tapGesture = UITapGestureRecognizer(target: self, action: #selector(reactionBubbleTapped))
            emojiLabel.addGestureRecognizer(tapGesture)
            emojiLabel.isUserInteractionEnabled = true
            
            NSLayoutConstraint.activate([
                emojiLabel.widthAnchor.constraint(equalToConstant: 20),
                emojiLabel.heightAnchor.constraint(equalToConstant: 20)
            ])
            
            return emojiLabel
        }
    }
    
    @objc private func reactionBubbleTapped() {
        guard let message = message else { return }
        showReactionInfo(for: message)
    }
    
    private func showReactionInfo(for message: BaseMessage) {
        // Use callback to present from view controller
        onReactionInfoTap?(message)
    }

    func configure(message: BaseMessage, isOutgoing: Bool, replyCount: Int = 0, receiverType: CometChat.ReceiverType = .user, isLatestOutgoingMessage: Bool = false, readByUsers: [User] = []) {
        self.message = message
        self.isOutgoing = isOutgoing
        self.receiverType = receiverType
        self.isLatestOutgoingMessage = isLatestOutgoingMessage
        self.readByUsers = readByUsers
        
        // Set current message for swipe handler
        swipeHandler?.currentMessage = message
        
        // Update reply icon position based on message direction
        // Outgoing messages: reply icon on right (swipe left to reply)
        // Incoming messages: reply icon on left (swipe right to reply)
        replyIconLeadingConstraint?.isActive = !isOutgoing
        replyIconTrailingConstraint?.isActive = isOutgoing
        
        // Check if message is deleted first (for any message type)
        if let textMessage = message as? TextMessage {
            if textMessage.deletedAt > 0 {
                // Message is deleted - hide everything and don't display it
                messageLabel.text = ""
                bubbleView.isHidden = true
                reactionsContainer.isHidden = true
                reactionsHeightConstraint.constant = 0
                replyCountButton.isHidden = true
                threadReplyButton.isHidden = true
                editedLabel.isHidden = true
                updateBottomConstraints(hasReactions: false, hasReplyCount: false, hasThreadReply: false, hasEdited: false)
                return
            }
        }
        
        // Ensure bubble is visible for non-deleted messages
        bubbleView.isHidden = false
        
        // Reset sender avatar and seen indicator
        senderAvatarImageView.isHidden = true
        senderAvatarInitialsLabel.isHidden = true
        seenIndicatorView.isHidden = true
        seenIndicatorView.reset()
        
        // Reset bubble leading constraints
        bubbleLeadingWithAvatarConstraint?.isActive = false
        bubbleLeadingWithoutAvatarConstraint?.isActive = false
        
        // Hide media views initially and reset constraints
        mediaImageView.isHidden = true
        fileContainerView.isHidden = true
        bubbleView.isHidden = false // Show bubble by default
        messageLabel.isHidden = false
        // Reset label constraints
        messageLabelTopToImageConstraint.isActive = false
        messageLabelTopToBubbleConstraint.isActive = true
        messageLabelBottomToBubbleConstraint.isActive = true
        messageLabelBottomConstraint?.isActive = false
        
        // Reset reply header completely
        replyHeaderContainer.isHidden = true
        replySenderLabel.isHidden = true
        replySenderLabel.text = nil
        replyPreviewLabel.text = nil
        messageLabelTopToReplyHeaderConstraint.isActive = false
        
        // Reset message label constraint to default (top of bubble)
        messageLabelTopToImageConstraint.isActive = false
        messageLabelTopToBubbleConstraint.isActive = true
        // Remove any bottom constraint that might have been set for image captions
        if let labelBottomConstraint = messageLabelBottomConstraint {
            labelBottomConstraint.isActive = false
            messageLabelBottomConstraint = nil
        }
        
        // Reset image constraints - deactivate any existing dynamic constraints
        // This ensures we don't have conflicting constraints when switching between message types
        if let leadingConstraint = mediaImageViewLeadingConstraint {
            leadingConstraint.isActive = false
            mediaImageViewLeadingConstraint = nil
        }
        if let trailingConstraint = mediaImageViewTrailingConstraint {
            trailingConstraint.isActive = false
            mediaImageViewTrailingConstraint = nil
        }
        if let bottomConstraint = mediaImageViewBottomConstraint {
            bottomConstraint.isActive = false
            mediaImageViewBottomConstraint = nil
        }
        if let labelBottomConstraint = messageLabelBottomConstraint {
            labelBottomConstraint.isActive = false
            messageLabelBottomConstraint = nil
        }
        
        // Also remove aspect ratio constraint if it exists
        imageAspectRatioConstraint?.isActive = false
        imageAspectRatioConstraint = nil
        
        // Reset file container constraints
        fileContainerHeightConstraint?.isActive = false
        fileContainerTopConstraint?.isActive = false
        fileContainerBottomConstraint?.isActive = false
        
        if let textMessage = message as? TextMessage {
            // Check if text is empty or just whitespace
            let trimmedText = textMessage.text.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmedText.isEmpty {
                // Empty text - don't show "Message", just show empty
                messageLabel.text = ""
            } else {
                messageLabel.text = textMessage.text
            }
            // Text messages: show bubble, size to content
            bubbleView.isHidden = false
            mediaImageView.isHidden = true
            fileContainerView.isHidden = true
            fileContainerHeightConstraint?.isActive = false
            fileContainerTopConstraint?.isActive = false
            fileContainerBottomConstraint?.isActive = false
            fileContainerLeadingConstraint?.isActive = false
            fileContainerTrailingConstraint?.isActive = false
            messageLabel.isHidden = false
            loadedMediaId = nil
            bubbleMinWidthConstraint?.isActive = true
            
            // Use bubble-based constraints for text
            messageLabelTopToImageConstraint.isActive = false
            // Note: messageLabelTopToBubbleConstraint will be set by configureReplyHeader()
            // if there's no reply, or messageLabelTopToReplyHeaderConstraint if there is a reply
            // We set bubble constraint as default here, configureReplyHeader() will override if needed
            messageLabelTopToBubbleConstraint.isActive = true
            messageLabelBottomConstraint?.isActive = false
            messageLabelBottomToBubbleConstraint.isActive = true
            // Constrain wrapping to the same max width as bubble (75% - padding)
            let maxBubbleWidth = UIScreen.main.bounds.width * 0.75 - 20
            messageLabel.preferredMaxLayoutWidth = maxBubbleWidth
            
            // Apply bubble constraints for text messages
            // For incoming group messages with avatar, use avatar constraint instead
            if receiverType == .group && !isOutgoing {
                // Sender avatar will handle leading constraint
                leadingConstraint.isActive = false
            } else {
                leadingConstraint.isActive = !isOutgoing
            }
            trailingConstraint.isActive = isOutgoing
            
            // Deactivate image-based reaction constraints for text messages
            reactionsLeadingToImageConstraint?.isActive = false
            reactionsTrailingToImageConstraint?.isActive = false
            // Remove old centerY constraint if exists
            reactionsContainer.constraints.forEach { constraint in
                if constraint.firstAttribute == .centerY && constraint.secondItem === mediaImageView {
                    constraint.isActive = false
                }
            }
            
            // Position reactions parallel to bubble (4px spacing) - same for all chat types
            // Outgoing messages (right side): reactions on left
            // Incoming messages (left side): reactions on right
            reactionsLeadingConstraint.isActive = !isOutgoing // Right side for incoming
            reactionsTrailingConstraint.isActive = isOutgoing // Left side for outgoing
            
            // Remove old centerY constraints before creating new one
            reactionsContainer.constraints.forEach { constraint in
                if constraint.firstAttribute == .centerY || constraint.firstAttribute == .bottom {
                    constraint.isActive = false
                }
            }
            // Center Y with bubble for text messages
            reactionsContainer.centerYAnchor.constraint(equalTo: bubbleView.centerYAnchor).isActive = true
        } else if let mediaMessage = message as? MediaMessage {
            // Handle media messages - show image or file based on type
            configureMediaMessage(mediaMessage)
            
            // Don't apply bubble constraints for image messages (they don't use bubble)
            if mediaMessage.messageType != .image {
                // For incoming group messages with avatar, use avatar constraint instead
                if receiverType == .group && !isOutgoing {
                    // Sender avatar will handle leading constraint
                    leadingConstraint.isActive = false
                } else {
                    leadingConstraint.isActive = !isOutgoing
                }
                trailingConstraint.isActive = isOutgoing
                
                // For file messages, deactivate image-based constraints and use bubble-based
                reactionsLeadingToImageConstraint?.isActive = false
                reactionsTrailingToImageConstraint?.isActive = false
                // Remove old centerY constraint if exists
                reactionsContainer.constraints.forEach { constraint in
                    if constraint.firstAttribute == .centerY && constraint.secondItem === mediaImageView {
                        constraint.isActive = false
                    }
                }
                
                // Position reactions parallel to bubble (4px spacing) for file messages
                // Outgoing messages (right side): reactions on left
                // Incoming messages (left side): reactions on right
                reactionsLeadingConstraint.isActive = !isOutgoing // Right side for incoming
                reactionsTrailingConstraint.isActive = isOutgoing // Left side for outgoing
                
                // Remove old centerY constraints before creating new one
                reactionsContainer.constraints.forEach { constraint in
                    if constraint.firstAttribute == .centerY || constraint.firstAttribute == .bottom {
                        constraint.isActive = false
                    }
                }
                // Center Y with bubble for file messages
                reactionsContainer.centerYAnchor.constraint(equalTo: bubbleView.centerYAnchor).isActive = true
            }
        } else {
            // Fallback for other message types
            messageLabel.text = "📎 Media"
            bubbleView.isHidden = false
            fileContainerHeightConstraint?.isActive = false
            fileContainerTopConstraint?.isActive = false
            fileContainerBottomConstraint?.isActive = false
            fileContainerLeadingConstraint?.isActive = false
            fileContainerTrailingConstraint?.isActive = false
            leadingConstraint.isActive = !isOutgoing
            trailingConstraint.isActive = isOutgoing
        }

        if isOutgoing {
            bubbleView.backgroundColor = .systemBlue
            messageLabel.textColor = .white
            // Update file container background for outgoing
            fileContainerView.backgroundColor = UIColor.white.withAlphaComponent(0.2)
        } else {
            bubbleView.backgroundColor = .systemGray5
            messageLabel.textColor = .label
            // Update file container background for incoming
            fileContainerView.backgroundColor = UIColor.white.withAlphaComponent(0.3)
        }
        
        // Configure reply header (must be done AFTER all message type configuration)
        // This ensures the reply header appears at the top of the bubble with proper constraints
        configureReplyHeader()
        
        // Update reactions
        updateReactions()
        
        // Update reply count
        updateReplyCount(replyCount)
        
        // Update thread reply indicator (if message is a reply in thread)
        updateThreadReplyIndicator(message: message)
        
        // Update edited indicator (if message was edited)
        updateEditedIndicator(message: message)
        
        // Update sender avatar (Instagram-style for incoming group messages)
        updateSenderAvatar()
        
        // Update seen indicator (Instagram-style "seen by" for group messages)
        updateSeenIndicator()
        
        // Don't force layout here - let UITableView handle sizing automatically
        // This prevents lag during scrolling
        
        // Debug: print bubble height after layout to diagnose sizing
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            self.contentView.layoutIfNeeded()
            let bubbleHeight = self.bubbleView.frame.height
            let bubbleWidth = self.bubbleView.frame.width
            print("🟦 [MessageBubbleCell] messageId=\(message.id) bubble size: \(bubbleWidth)x\(bubbleHeight) text='\(self.messageLabel.text ?? "")'")
        }
    }
    
    private func configureMediaMessage(_ mediaMessage: MediaMessage) {
        guard let attachment = mediaMessage.attachment else {
            messageLabel.text = "📎 Media"
            return
        }
        
        let messageType = mediaMessage.messageType
        
            // Handle images
        if messageType == .image {
            // Hide bubble for images - show only the image
            bubbleView.isHidden = true
            fileContainerView.isHidden = true
            fileContainerHeightConstraint?.isActive = false
            fileContainerTopConstraint?.isActive = false
            fileContainerBottomConstraint?.isActive = false
            fileContainerLeadingConstraint?.isActive = false
            fileContainerTrailingConstraint?.isActive = false
            mediaImageView.isHidden = false
            bubbleMinWidthConstraint?.isActive = false
            
            // Deactivate bubble-based reaction constraints
            reactionsLeadingConstraint.isActive = false
            reactionsTrailingConstraint.isActive = false
            
            // Create and activate image-based reaction constraints
            reactionsLeadingToImageConstraint?.isActive = false
            reactionsTrailingToImageConstraint?.isActive = false
            
            reactionsLeadingToImageConstraint = reactionsContainer.leadingAnchor.constraint(equalTo: mediaImageView.trailingAnchor, constant: 4)
            reactionsTrailingToImageConstraint = reactionsContainer.trailingAnchor.constraint(equalTo: mediaImageView.leadingAnchor, constant: -4)
            
            // Position reactions parallel to image (4px spacing)
            // Outgoing messages (right side): reactions on left
            // Incoming messages (left side): reactions on right
            reactionsLeadingToImageConstraint?.isActive = !isOutgoing // Right side for incoming
            reactionsTrailingToImageConstraint?.isActive = isOutgoing // Left side for outgoing
            
            // Remove old centerY constraints before creating new one
            reactionsContainer.constraints.forEach { constraint in
                if constraint.firstAttribute == .centerY || constraint.firstAttribute == .bottom {
                    constraint.isActive = false
                }
            }
            // Update centerY to align with image
            reactionsContainer.centerYAnchor.constraint(equalTo: mediaImageView.centerYAnchor).isActive = true
            
            // Deactivate any existing constraints
            if let leadingConstraint = mediaImageViewLeadingConstraint {
                leadingConstraint.isActive = false
            }
            if let trailingConstraint = mediaImageViewTrailingConstraint {
                trailingConstraint.isActive = false
            }
            if let bottomConstraint = mediaImageViewBottomConstraint {
                bottomConstraint.isActive = false
            }
            
            // Create new constraints based on message direction
            // Set primary side constraint - width will be determined by aspect ratio and max width
            if isOutgoing {
                // Outgoing: align to right edge
                mediaImageViewTrailingConstraint = mediaImageView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -16)
                mediaImageViewTrailingConstraint?.priority = UILayoutPriority(1000)
                mediaImageViewTrailingConstraint?.isActive = true
                // Ensure it doesn't go too far left
                mediaImageViewLeadingConstraint = mediaImageView.leadingAnchor.constraint(greaterThanOrEqualTo: contentView.leadingAnchor, constant: 60)
                mediaImageViewLeadingConstraint?.priority = UILayoutPriority(999)
                mediaImageViewLeadingConstraint?.isActive = true
            } else {
                // Incoming: align to left edge
                mediaImageViewLeadingConstraint = mediaImageView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 16)
                mediaImageViewLeadingConstraint?.priority = UILayoutPriority(1000)
                mediaImageViewLeadingConstraint?.isActive = true
                // Ensure it doesn't go too far right
                mediaImageViewTrailingConstraint = mediaImageView.trailingAnchor.constraint(lessThanOrEqualTo: contentView.trailingAnchor, constant: -60)
                mediaImageViewTrailingConstraint?.priority = UILayoutPriority(999)
                mediaImageViewTrailingConstraint?.isActive = true
            }
            
            // Show caption if available (below image, without bubble)
            if let caption = mediaMessage.caption, !caption.isEmpty {
                messageLabel.isHidden = false
                messageLabel.text = caption
                messageLabel.textColor = .label
                messageLabel.backgroundColor = .clear
                // Position label below image
                messageLabelTopToBubbleConstraint.isActive = false
                messageLabelTopToImageConstraint.isActive = true
                // Label should be at bottom for caption (determines cell height)
                messageLabelBottomToBubbleConstraint.isActive = false
                messageLabelBottomConstraint = messageLabel.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -4)
                messageLabelBottomConstraint?.priority = UILayoutPriority(999)
                messageLabelBottomConstraint?.isActive = true
            } else {
                messageLabel.isHidden = true
                messageLabelTopToImageConstraint.isActive = false
                messageLabelTopToBubbleConstraint.isActive = true
                messageLabelBottomToBubbleConstraint.isActive = false
                // Image should be at bottom when no caption (determines cell height)
                mediaImageViewBottomConstraint = mediaImageView.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -4)
                mediaImageViewBottomConstraint?.priority = UILayoutPriority(999)
                mediaImageViewBottomConstraint?.isActive = true
            }
            
            // Load image from URL
            let imageUrl = attachment.fileUrl
            let cacheKey = NSNumber(value: mediaMessage.id)
            if let cached = MessageBubbleCell.imageCache.object(forKey: cacheKey) {
                mediaImageView.image = cached
                updateImageConstraints(for: cached)
                loadedMediaId = mediaMessage.id
            } else if !imageUrl.isEmpty, let url = URL(string: imageUrl) {
                loadImage(from: url, messageId: mediaMessage.id)
            } else if let filePath = mediaMessage.filePath, !filePath.isEmpty, let url = URL(string: filePath) {
                loadImage(from: url, messageId: mediaMessage.id)
            } else {
                // Fallback: show placeholder
                mediaImageView.image = UIImage(systemName: "photo")
                mediaImageView.tintColor = .systemGray
                loadedMediaId = mediaMessage.id
            }
        }
        // Handle files (PDF, documents, etc.)
        else if messageType == .file {
            messageLabel.isHidden = true
            mediaImageView.isHidden = true
            fileContainerView.isHidden = false
            fileContainerHeightConstraint?.isActive = true
            fileContainerTopConstraint?.isActive = true
            fileContainerBottomConstraint?.isActive = true
            fileContainerLeadingConstraint?.isActive = true
            fileContainerTrailingConstraint?.isActive = true
            loadedMediaId = nil
            bubbleMinWidthConstraint?.isActive = false
            
            // Deactivate image-based reaction constraints for file messages
            reactionsLeadingToImageConstraint?.isActive = false
            reactionsTrailingToImageConstraint?.isActive = false
            // Remove old centerY constraint if exists
            reactionsContainer.constraints.forEach { constraint in
                if constraint.firstAttribute == .centerY && constraint.secondItem === mediaImageView {
                    constraint.isActive = false
                }
            }
            
            // Position reactions parallel to bubble (4px spacing) for file messages
            // Outgoing messages (right side): reactions on left
            // Incoming messages (left side): reactions on right
            reactionsLeadingConstraint.isActive = !isOutgoing // Right side for incoming
            reactionsTrailingConstraint.isActive = isOutgoing // Left side for outgoing
            
            // Remove old centerY constraints before creating new one
            reactionsContainer.constraints.forEach { constraint in
                if constraint.firstAttribute == .centerY {
                    constraint.isActive = false
                }
            }
            // Center Y with bubble for file messages
            reactionsContainer.centerYAnchor.constraint(equalTo: bubbleView.centerYAnchor).isActive = true
            
            // Set file icon based on extension
            let fileExtension = attachment.fileExtension.lowercased()
            let fileIcon = getFileIcon(for: fileExtension)
            fileIconImageView.image = UIImage(systemName: fileIcon)
            
            // Set file name
            fileNameLabel.text = attachment.fileName.isEmpty ? "File" : attachment.fileName
            fileNameLabel.textColor = isOutgoing ? .white : .label
            
            // Set file size
            let fileSize = attachment.fileSize
            if fileSize > 0 {
                fileSizeLabel.text = formatFileSize(Int(fileSize))
            } else {
                fileSizeLabel.text = "Unknown size"
            }
            fileSizeLabel.textColor = isOutgoing ? .white.withAlphaComponent(0.8) : .secondaryLabel
            
            // Adjust icon color
            fileIconImageView.tintColor = isOutgoing ? .white : .systemBlue
        }
        // Handle other media types (video, audio)
        else {
            messageLabel.isHidden = false
            mediaImageView.isHidden = true
            fileContainerView.isHidden = true
            fileContainerHeightConstraint?.isActive = false
            fileContainerTopConstraint?.isActive = false
            fileContainerBottomConstraint?.isActive = false
            fileContainerLeadingConstraint?.isActive = false
            fileContainerTrailingConstraint?.isActive = false
            bubbleMinWidthConstraint?.isActive = true
            
            let mediaTypeIcon = messageType == .video ? "🎥" : (messageType == .audio ? "🎵" : "📎")
            messageLabel.text = "\(mediaTypeIcon) Media"
            
            // Deactivate image-based reaction constraints for other media types
            reactionsLeadingToImageConstraint?.isActive = false
            reactionsTrailingToImageConstraint?.isActive = false
            // Remove old centerY constraint if exists
            reactionsContainer.constraints.forEach { constraint in
                if constraint.firstAttribute == .centerY && constraint.secondItem === mediaImageView {
                    constraint.isActive = false
                }
            }
            
            // Position reactions parallel to bubble (4px spacing) for other media types
            // Outgoing messages (right side): reactions on left
            // Incoming messages (left side): reactions on right
            reactionsLeadingConstraint.isActive = !isOutgoing // Right side for incoming
            reactionsTrailingConstraint.isActive = isOutgoing // Left side for outgoing
            
            // Remove old centerY constraints before creating new one
            reactionsContainer.constraints.forEach { constraint in
                if constraint.firstAttribute == .centerY {
                    constraint.isActive = false
                }
            }
            // Center Y with bubble for other media types
            reactionsContainer.centerYAnchor.constraint(equalTo: bubbleView.centerYAnchor).isActive = true
        }
    }
    
    private func loadImage(from url: URL, messageId: Int?) {
        // Check if it's a local file
        if url.isFileURL {
            if let imageData = try? Data(contentsOf: url),
               let image = UIImage(data: imageData) {
                DispatchQueue.main.async {
                    self.mediaImageView.image = image
                    self.updateImageConstraints(for: image)
                    if let id = messageId {
                        MessageBubbleCell.imageCache.setObject(image, forKey: NSNumber(value: id))
                        self.loadedMediaId = id
                    }
                }
            } else {
                // Fallback placeholder
                DispatchQueue.main.async {
                    self.mediaImageView.image = UIImage(systemName: "photo")
                    self.mediaImageView.tintColor = .systemGray
                    if let id = messageId {
                        self.loadedMediaId = id
                    }
                }
            }
        } else {
            // Load from remote URL using URLSession
            URLSession.shared.dataTask(with: url) { [weak self] data, response, error in
                guard let self = self, let data = data, error == nil,
                      let image = UIImage(data: data) else {
                    DispatchQueue.main.async {
                        self?.mediaImageView.image = UIImage(systemName: "photo")
                        self?.mediaImageView.tintColor = .systemGray
                        if let id = messageId {
                            self?.loadedMediaId = id
                        }
                    }
                    return
                }
                DispatchQueue.main.async {
                    self.mediaImageView.image = image
                    self.updateImageConstraints(for: image)
                    if let id = messageId {
                        MessageBubbleCell.imageCache.setObject(image, forKey: NSNumber(value: id))
                        self.loadedMediaId = id
                    }
                }
            }.resume()
        }
    }
    
    private var imageAspectRatioConstraint: NSLayoutConstraint?
    
    private func updateImageConstraints(for image: UIImage) {
        // Remove existing aspect ratio constraint
        imageAspectRatioConstraint?.isActive = false
        imageAspectRatioConstraint = nil
        
        // Calculate aspect ratio from image
        let imageSize = image.size
        guard imageSize.height > 0 else { return }
        
        let aspectRatio = imageSize.width / imageSize.height
        
        // Calculate max width (75% of screen like Telegram/Instagram)
        let maxWidth = UIScreen.main.bounds.width * 0.75
        let maxHeight: CGFloat = 400
        
        // Calculate display size maintaining aspect ratio
        var displayWidth = imageSize.width
        var displayHeight = imageSize.height
        
        // Scale down if too wide
        if displayWidth > maxWidth {
            displayWidth = maxWidth
            displayHeight = displayWidth / aspectRatio
        }
        
        // Scale down if too tall
        if displayHeight > maxHeight {
            displayHeight = maxHeight
            displayWidth = displayHeight * aspectRatio
        }
        
        // Ensure minimum size (like Telegram/Instagram)
        displayWidth = max(displayWidth, 150)
        displayHeight = max(displayHeight, 150)
        
        // Add aspect ratio constraint to maintain image proportions
        // This ensures consistent sizing like Instagram/Telegram
        imageAspectRatioConstraint = mediaImageView.widthAnchor.constraint(equalTo: mediaImageView.heightAnchor, multiplier: aspectRatio)
        imageAspectRatioConstraint?.priority = UILayoutPriority(999)
        imageAspectRatioConstraint?.isActive = true
        
        // Make image view rounded corners for cleaner look (like Instagram/Telegram)
        mediaImageView.layer.cornerRadius = 12
        mediaImageView.layer.masksToBounds = true
        mediaImageView.contentMode = .scaleAspectFit // Show full image without cropping
        
        // Notify that image has loaded so table view can update cell height
        DispatchQueue.main.async { [weak self] in
            self?.onImageLoaded?()
        }
    }
    
    private func getFileIcon(for extension: String) -> String {
        switch `extension` {
        case "pdf":
            return "doc.fill"
        case "doc", "docx":
            return "doc.text.fill"
        case "xls", "xlsx":
            return "tablecells.fill"
        case "ppt", "pptx":
            return "rectangle.stack.fill"
        case "txt":
            return "doc.plaintext.fill"
        case "zip", "rar":
            return "archivebox.fill"
        default:
            return "doc.fill"
        }
    }
    
    private func formatFileSize(_ bytes: Int) -> String {
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useKB, .useMB, .useGB]
        formatter.countStyle = .file
        return formatter.string(fromByteCount: Int64(bytes))
    }
    
    // MARK: - Dust Particle Animation (Telegram-style)
    
    func playDeleteAnimation(completion: @escaping () -> Void) {
        // Ensure layout is complete before animation
        layoutIfNeeded()
        contentView.layoutIfNeeded()
        bubbleView.layoutIfNeeded()
        mediaImageView.layoutIfNeeded()
        
        // Determine which view to animate based on message type
        // For images, animate the image view; for others, animate the bubble
        let sourceView: UIView
        if !mediaImageView.isHidden && bubbleView.isHidden {
            // Image message - animate the image view
            sourceView = mediaImageView
        } else {
            // Text or file message - animate the bubble view
            sourceView = bubbleView
        }
        
        // Validate source view has valid bounds
        guard sourceView.bounds.width > 0 && sourceView.bounds.height > 0 else {
            print("⚠️ [MessageBubbleCell] Source view has invalid bounds: \(sourceView.bounds), completing immediately")
            // Hide content and complete
            messageLabel.alpha = 0
            mediaImageView.alpha = 0
            fileContainerView.alpha = 0
            reactionsContainer.alpha = 0
            replyCountButton.alpha = 0
            threadReplyButton.alpha = 0
            editedLabel.alpha = 0
            completion()
            return
        }
        
        print("✅ [MessageBubbleCell] Starting delete animation for view: \(type(of: sourceView)), bounds: \(sourceView.bounds), isOutgoing: \(isOutgoing)")
        
        // Hide other content immediately (but keep sourceView visible for snapshot)
        messageLabel.alpha = 0
        fileContainerView.alpha = 0
        reactionsContainer.alpha = 0
        replyCountButton.alpha = 0
        threadReplyButton.alpha = 0
        editedLabel.alpha = 0
        
        // Create and use Telegram-style delete animator
        // The animator will create snapshot BEFORE hiding, then hide the source view
        deleteAnimator = MessageDeleteAnimator(isOutgoing: isOutgoing)
        deleteAnimator?.animateDeletion(sourceView: sourceView) { [weak self] in
            // Clean up animator reference
            self?.deleteAnimator = nil
            completion()
        }
    }
    
    private func setupDustParticles() {
        // Remove existing emitter if any
        emitterLayer?.removeFromSuperlayer()
        
        // Ensure layout is up to date
        bubbleView.layoutIfNeeded()
        dustParticleView.layoutIfNeeded()
        
        // Create emitter layer
        let emitter = CAEmitterLayer()
        let bubbleBounds = bubbleView.bounds
        emitter.emitterPosition = CGPoint(x: bubbleBounds.midX, y: bubbleBounds.midY)
        emitter.emitterSize = bubbleBounds.size
        emitter.emitterShape = .rectangle
        emitter.renderMode = .additive
        
        // Create dust particle cells - multiple sizes for realistic effect
        var cells: [CAEmitterCell] = []
        
        // Small particles (most common)
        let smallCell = CAEmitterCell()
        smallCell.contents = createParticleImage(size: CGSize(width: 1.5, height: 1.5), color: UIColor.systemGray.withAlphaComponent(0.8)).cgImage
        smallCell.birthRate = 40.0
        smallCell.lifetime = 0.6
        smallCell.velocity = 60
        smallCell.velocityRange = 40
        smallCell.emissionRange = .pi * 2
        smallCell.scale = 0.4
        smallCell.scaleRange = 0.2
        smallCell.alphaSpeed = -2.0
        smallCell.alphaRange = 0.2
        smallCell.yAcceleration = 30
        cells.append(smallCell)
        
        // Medium particles
        let mediumCell = CAEmitterCell()
        mediumCell.contents = createParticleImage(size: CGSize(width: 2.5, height: 2.5), color: UIColor.systemGray.withAlphaComponent(0.9)).cgImage
        mediumCell.birthRate = 25.0
        mediumCell.lifetime = 0.7
        mediumCell.velocity = 80
        mediumCell.velocityRange = 50
        mediumCell.emissionRange = .pi * 2
        mediumCell.scale = 0.6
        mediumCell.scaleRange = 0.3
        mediumCell.alphaSpeed = -1.8
        mediumCell.alphaRange = 0.3
        mediumCell.yAcceleration = 50
        cells.append(mediumCell)
        
        // Large particles (fewer)
        let largeCell = CAEmitterCell()
        largeCell.contents = createParticleImage(size: CGSize(width: 3.5, height: 3.5), color: UIColor.systemGray.withAlphaComponent(1.0)).cgImage
        largeCell.birthRate = 15.0
        largeCell.lifetime = 0.8
        largeCell.velocity = 100
        largeCell.velocityRange = 60
        largeCell.emissionRange = .pi * 2
        largeCell.scale = 0.8
        largeCell.scaleRange = 0.4
        largeCell.alphaSpeed = -1.5
        largeCell.alphaRange = 0.4
        largeCell.yAcceleration = 70
        cells.append(largeCell)
        
        emitter.emitterCells = cells
        emitter.birthRate = 1.0
        
        // Add to dust particle view
        dustParticleView.layer.addSublayer(emitter)
        emitterLayer = emitter
    }
    
    private func createParticleImage(size: CGSize, color: UIColor) -> UIImage {
        let renderer = UIGraphicsImageRenderer(size: size)
        return renderer.image { context in
            color.setFill()
            context.cgContext.fillEllipse(in: CGRect(origin: .zero, size: size))
        }
    }
    
    override func systemLayoutSizeFitting(_ targetSize: CGSize, withHorizontalFittingPriority horizontalFittingPriority: UILayoutPriority, verticalFittingPriority: UILayoutPriority) -> CGSize {
        // Set content view width to target width for proper sizing
        contentView.frame = CGRect(origin: .zero, size: CGSize(width: targetSize.width, height: 0))
        contentView.setNeedsLayout()
        contentView.layoutIfNeeded()
        
        // Calculate size based on content - use compressed size for height
        let size = contentView.systemLayoutSizeFitting(
            CGSize(width: targetSize.width, height: UIView.layoutFittingCompressedSize.height),
            withHorizontalFittingPriority: horizontalFittingPriority,
            verticalFittingPriority: .fittingSizeLevel
        )
        
        // Return content-based size - ensure width matches target, height from content
        return CGSize(width: targetSize.width, height: max(size.height, 36)) // Minimum cell height
    }
}

// MARK: - Swipe-to-Reply Gesture Handling

extension MessageBubbleCell {
    
    /// Handles pan gesture for swipe-to-reply
    @objc private func handleSwipeGesture(_ gesture: UIPanGestureRecognizer) {
        swipeHandler?.handlePanGesture(
            gesture,
            contentView: swipeContainerView,
            replyIconView: replyIconView,
            isOutgoing: isOutgoing
        )
    }
}

// MARK: - UIGestureRecognizerDelegate

extension MessageBubbleCell {
    
    /// Gesture recognizer delegate: allows simultaneous gestures
    /// This is critical - we need to allow vertical scrolling while detecting horizontal swipes
    public override func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer) -> Bool {
        // Allow simultaneous recognition with table view's pan gesture
        // This enables vertical scrolling while still detecting horizontal swipes
        return otherGestureRecognizer is UIPanGestureRecognizer
    }
    
    /// Gesture recognizer delegate: determines if gesture should begin
    /// Only begin if gesture is primarily horizontal
    public override func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
        guard let panGesture = gestureRecognizer as? UIPanGestureRecognizer else {
            return false
        }
        
        let translation = panGesture.translation(in: gestureRecognizer.view)
        let velocity = panGesture.velocity(in: gestureRecognizer.view)
        
        // Determine if this is a horizontal swipe
        // Check both translation and velocity to ensure it's horizontal
        let horizontalMovement = abs(translation.x)
        let verticalMovement = abs(translation.y)
        
        // Only begin if horizontal movement is greater than vertical (primarily horizontal)
        // Also check velocity to catch fast horizontal swipes
        let isHorizontal = horizontalMovement > verticalMovement || abs(velocity.x) > abs(velocity.y)
        
        // For outgoing messages: only allow left swipe (negative X)
        // For incoming messages: only allow right swipe (positive X)
        if isOutgoing {
            // Outgoing: swipe left (negative X) to reply
            return isHorizontal && translation.x < 0
        } else {
            // Incoming: swipe right (positive X) to reply
            return isHorizontal && translation.x > 0
        }
    }
}

// MARK: - SwipeToReplyDelegate

extension MessageBubbleCell: SwipeToReplyDelegate {
    func didSwipeToReply(message: BaseMessage) {
        // Call the callback
        onSwipeToReply?(message)
    }
}

extension MessageBubbleCell {
    
    override func prepareForReuse() {
        super.prepareForReuse()
        
        // Clean up dust particle animation (legacy)
        emitterLayer?.removeFromSuperlayer()
        emitterLayer = nil
        dustParticleView.isHidden = true
        
        // Clean up delete animator if any
        deleteAnimator?.cancel()
        deleteAnimator = nil
        
        // Reset swipe-to-reply state
        swipeHandler?.reset()
        swipeContainerView.transform = .identity
        replyIconView.isHidden = true
        replyIconView.alpha = 0
        replyIconView.transform = CGAffineTransform(scaleX: 0.5, y: 0.5)
        replyIconLeadingConstraint?.isActive = false
        replyIconTrailingConstraint?.isActive = false
        
        // Reset reply header completely (reuse-safe)
        replyHeaderContainer.isHidden = true
        replySenderLabel.isHidden = true
        replySenderLabel.text = nil
        replyPreviewLabel.text = nil
        messageLabelTopToReplyHeaderConstraint.isActive = false
        messageLabelTopToBubbleConstraint.isActive = true
        
        // Restore all alphas and transforms (for cell reuse)
        bubbleView.alpha = 1
        bubbleView.transform = .identity
        bubbleView.layer.borderWidth = 0
        bubbleView.layer.borderColor = nil
        bubbleView.layer.shadowOpacity = 0
        messageLabel.alpha = 1
        mediaImageView.alpha = 1
        fileContainerView.alpha = 1
        reactionsContainer.alpha = 1
        replyCountButton.alpha = 1
        
        // Reset all dynamic constraints when reusing cell to avoid conflicts
        imageAspectRatioConstraint?.isActive = false
        imageAspectRatioConstraint = nil
        
        mediaImageViewBottomConstraint?.isActive = false
        mediaImageViewBottomConstraint = nil
        
        messageLabelBottomConstraint?.isActive = false
        messageLabelBottomConstraint = nil
        messageLabelBottomToBubbleConstraint?.isActive = false
        
        // Reset image view constraints
        mediaImageViewLeadingConstraint?.isActive = false
        mediaImageViewLeadingConstraint = nil
        mediaImageViewTrailingConstraint?.isActive = false
        mediaImageViewTrailingConstraint = nil
        fileContainerHeightConstraint?.isActive = false
        fileContainerTopConstraint?.isActive = false
        fileContainerBottomConstraint?.isActive = false
        fileContainerLeadingConstraint?.isActive = false
        fileContainerTrailingConstraint?.isActive = false
        
        // Reset label constraints
        messageLabelTopToImageConstraint.isActive = false
        messageLabelTopToBubbleConstraint.isActive = true
        messageLabelBottomToBubbleConstraint.isActive = true
        
        // Reset thread reply and edited label constraints
        threadReplyTopToReplyCountConstraint.isActive = false
        threadReplyTopToBubbleConstraint.isActive = false
        editedLabelTopToThreadReplyConstraint.isActive = false
        editedLabelTopToReplyCountConstraint.isActive = false
        editedLabelTopToBubbleConstraint.isActive = false
        threadReplyButton.isHidden = true
        editedLabel.isHidden = true
        
        // Reset reactions positioning constraints
        reactionsLeadingConstraint.isActive = false
        reactionsTrailingConstraint.isActive = false
        reactionsLeadingToImageConstraint?.isActive = false
        reactionsTrailingToImageConstraint?.isActive = false
        // Remove all centerY constraints
        reactionsContainer.constraints.forEach { constraint in
            if constraint.firstAttribute == .centerY {
                constraint.isActive = false
            }
        }
        
        // Reset media tracking
        loadedMediaId = nil
        
        // Reset bottom constraints - deactivate all, then activate default
        bubbleBottomConstraint.isActive = false
        reactionsBottomConstraint.isActive = false
        replyButtonBottomConstraint.isActive = false
        bubbleBottomConstraint.isActive = true // Default state
        
        // Reset visibility
        bubbleView.isHidden = false
        mediaImageView.isHidden = true
        fileContainerView.isHidden = true
        messageLabel.isHidden = false
        loadedMediaId = nil
        
        // Reset image
        mediaImageView.image = nil
        
        // Reset message
        message = nil
        
        // Reset text
        messageLabel.text = nil
    }
}
