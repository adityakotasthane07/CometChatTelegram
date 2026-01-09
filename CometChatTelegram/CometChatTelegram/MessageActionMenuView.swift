//
//  MessageActionMenuView.swift
//  CometChatTelegram
//
//  Created by Aditya
//

import UIKit
import CometChatSDK

protocol MessageActionMenuDelegate: AnyObject {
    func didSelectShare()
    func didSelectCopy()
    func didSelectEdit()
    func didSelectInfo()
    func didSelectDelete()
    func didSelectReaction(_ emoji: String)
    func didSelectAddCustomReaction()
    func didToggleReaction(_ emoji: String, isCurrentlyReacted: Bool)
}

class MessageActionMenuView: UIView {
    
    weak var delegate: MessageActionMenuDelegate?
    var onDismiss: (() -> Void)? // Callback when menu is dismissed
    private var isMyMessage: Bool = false
    private var currentMessage: BaseMessage?
    
    private let backgroundOverlay = UIView()
    private let reactionsContainer = UIView()
    private let menuContainer = UIView()
    private let menuStackView = UIStackView()
    
    private let reactions = ["👍", "❤️", "😂", "😢", "🙏"]
    private weak var messageCell: MessageBubbleCell?
    private var originalCellTransform: CGAffineTransform = .identity
    private var reactionButtons: [UIButton] = []
    
    override init(frame: CGRect) {
        super.init(frame: frame)
        setupUI()
    }
    
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
    
    private func setupUI() {
        backgroundColor = .clear
        
        // Background overlay - completely transparent, no dimming
        backgroundOverlay.translatesAutoresizingMaskIntoConstraints = false
        backgroundOverlay.backgroundColor = .clear
        
        addSubview(backgroundOverlay)
        
        NSLayoutConstraint.activate([
            backgroundOverlay.topAnchor.constraint(equalTo: topAnchor),
            backgroundOverlay.leadingAnchor.constraint(equalTo: leadingAnchor),
            backgroundOverlay.trailingAnchor.constraint(equalTo: trailingAnchor),
            backgroundOverlay.bottomAnchor.constraint(equalTo: bottomAnchor)
        ])
        
        // Reactions picker - Enhanced glassmorphism capsule with glow
        reactionsContainer.translatesAutoresizingMaskIntoConstraints = true
        
        // Glassmorphism effect for reactions
        let reactionsBlur = UIBlurEffect(style: .systemMaterial)
        let reactionsBlurView = UIVisualEffectView(effect: reactionsBlur)
        reactionsBlurView.translatesAutoresizingMaskIntoConstraints = false
        reactionsBlurView.layer.cornerRadius = 28
        reactionsBlurView.clipsToBounds = true
        reactionsContainer.addSubview(reactionsBlurView)
        
        // Subtle gradient overlay - more opaque
        let gradientLayer = CAGradientLayer()
        gradientLayer.colors = [
            UIColor.white.withAlphaComponent(0.95).cgColor,
            UIColor.white.withAlphaComponent(0.9).cgColor
        ]
        gradientLayer.cornerRadius = 28
        reactionsContainer.layer.insertSublayer(gradientLayer, at: 0)
        
        reactionsContainer.backgroundColor = UIColor.white.withAlphaComponent(0.95) // More opaque
        reactionsContainer.layer.cornerRadius = 28
        reactionsContainer.layer.shadowColor = UIColor.black.cgColor
        reactionsContainer.layer.shadowOffset = CGSize(width: 0, height: 4)
        reactionsContainer.layer.shadowRadius = 16
        reactionsContainer.layer.shadowOpacity = 0.2
        
        // Add subtle border
        reactionsContainer.layer.borderWidth = 1
        reactionsContainer.layer.borderColor = UIColor.white.withAlphaComponent(0.5).cgColor
        
        let reactionsStack = UIStackView()
        reactionsStack.translatesAutoresizingMaskIntoConstraints = false
        reactionsStack.axis = .horizontal
        reactionsStack.spacing = 6
        reactionsStack.alignment = .center
        reactionsStack.distribution = .fill
        reactionsStack.isLayoutMarginsRelativeArrangement = true
        reactionsStack.layoutMargins = UIEdgeInsets(top: 6, left: 10, bottom: 6, right: 10)
        reactionsContainer.addSubview(reactionsStack)
        
        // Add reaction buttons with proper sizing
        reactionButtons.removeAll()
        for emoji in reactions {
            let button = UIButton(type: .system)
            button.setTitle(emoji, for: .normal)
            button.titleLabel?.font = .systemFont(ofSize: 30)
            button.addTarget(self, action: #selector(reactionButtonTapped(_:)), for: .touchUpInside)
            button.addTarget(self, action: #selector(reactionTouchDown(_:)), for: [.touchDown, .touchDragInside])
            button.addTarget(self, action: #selector(reactionTouchUp(_:)), for: [.touchUpInside, .touchUpOutside, .touchCancel, .touchDragOutside])
            button.translatesAutoresizingMaskIntoConstraints = false
            reactionsStack.addArrangedSubview(button)
            reactionButtons.append(button)
            
            NSLayoutConstraint.activate([
                button.widthAnchor.constraint(equalToConstant: 36),
                button.heightAnchor.constraint(equalToConstant: 36)
            ])
        }
        
        // Plus button for more reactions - simpler design, same size as reaction buttons
        let plusButton = UIButton(type: .system)
        plusButton.setTitle("+", for: .normal)
        plusButton.titleLabel?.font = .systemFont(ofSize: 20, weight: .semibold)
        plusButton.setTitleColor(.systemBlue, for: .normal)
        plusButton.backgroundColor = UIColor.systemBlue.withAlphaComponent(0.15)
        plusButton.layer.cornerRadius = 18
        plusButton.layer.borderWidth = 1.5
        plusButton.layer.borderColor = UIColor.systemBlue.cgColor
        plusButton.translatesAutoresizingMaskIntoConstraints = false
        plusButton.addTarget(self, action: #selector(plusButtonTapped(_:)), for: .touchUpInside)
        plusButton.addTarget(self, action: #selector(reactionTouchDown(_:)), for: [.touchDown, .touchDragInside])
        plusButton.addTarget(self, action: #selector(reactionTouchUp(_:)), for: [.touchUpInside, .touchUpOutside, .touchCancel, .touchDragOutside])
        reactionsStack.addArrangedSubview(plusButton)
        
        NSLayoutConstraint.activate([
            reactionsBlurView.topAnchor.constraint(equalTo: reactionsContainer.topAnchor),
            reactionsBlurView.leadingAnchor.constraint(equalTo: reactionsContainer.leadingAnchor),
            reactionsBlurView.trailingAnchor.constraint(equalTo: reactionsContainer.trailingAnchor),
            reactionsBlurView.bottomAnchor.constraint(equalTo: reactionsContainer.bottomAnchor),
            reactionsStack.topAnchor.constraint(equalTo: reactionsContainer.topAnchor),
            reactionsStack.leadingAnchor.constraint(equalTo: reactionsContainer.leadingAnchor),
            reactionsStack.trailingAnchor.constraint(equalTo: reactionsContainer.trailingAnchor),
            reactionsStack.bottomAnchor.constraint(equalTo: reactionsContainer.bottomAnchor),
            
            // Same size as reaction buttons (36x36 to fit perfectly inside with padding)
            plusButton.widthAnchor.constraint(equalToConstant: 36),
            plusButton.heightAnchor.constraint(equalToConstant: 36)
        ])
        
        // Update gradient frame when layout changes
        DispatchQueue.main.async {
            gradientLayer.frame = self.reactionsContainer.bounds
        }
        
        // Menu container - Glassmorphism with enhanced styling
        menuContainer.translatesAutoresizingMaskIntoConstraints = true
        
        // Glassmorphism blur effect
        let menuBlur = UIBlurEffect(style: .systemMaterial)
        let menuBlurView = UIVisualEffectView(effect: menuBlur)
        menuBlurView.translatesAutoresizingMaskIntoConstraints = false
        menuBlurView.layer.cornerRadius = 20
        menuBlurView.clipsToBounds = true
        menuContainer.addSubview(menuBlurView)
        
        // Subtle gradient overlay for depth - more opaque
        let menuGradient = CAGradientLayer()
        menuGradient.colors = [
            UIColor.white.withAlphaComponent(0.9).cgColor,
            UIColor.white.withAlphaComponent(0.85).cgColor
        ]
        menuGradient.cornerRadius = 20
        menuContainer.layer.insertSublayer(menuGradient, at: 0)
        
        menuContainer.backgroundColor = UIColor.white.withAlphaComponent(0.98) // More opaque
        menuContainer.alpha = 1.0
        menuContainer.layer.cornerRadius = 20
        menuContainer.layer.shadowColor = UIColor.black.cgColor
        menuContainer.layer.shadowOffset = CGSize(width: 0, height: 8)
        menuContainer.layer.shadowRadius = 24
        menuContainer.layer.shadowOpacity = 0.25
        menuContainer.isOpaque = false
        menuContainer.layer.masksToBounds = false
        
        // Subtle border for definition
        menuContainer.layer.borderWidth = 1
        menuContainer.layer.borderColor = UIColor.white.withAlphaComponent(0.8).cgColor
        
        menuStackView.translatesAutoresizingMaskIntoConstraints = false
        menuStackView.axis = .vertical
        menuStackView.spacing = 0
        menuStackView.distribution = .fill
        menuStackView.alignment = .fill
        menuStackView.isLayoutMarginsRelativeArrangement = false
        menuContainer.addSubview(menuStackView)
        
        NSLayoutConstraint.activate([
            menuBlurView.topAnchor.constraint(equalTo: menuContainer.topAnchor),
            menuBlurView.leadingAnchor.constraint(equalTo: menuContainer.leadingAnchor),
            menuBlurView.trailingAnchor.constraint(equalTo: menuContainer.trailingAnchor),
            menuBlurView.bottomAnchor.constraint(equalTo: menuContainer.bottomAnchor),
            menuStackView.topAnchor.constraint(equalTo: menuContainer.topAnchor, constant: 8),
            menuStackView.leadingAnchor.constraint(equalTo: menuContainer.leadingAnchor),
            menuStackView.trailingAnchor.constraint(equalTo: menuContainer.trailingAnchor),
            menuStackView.bottomAnchor.constraint(equalTo: menuContainer.bottomAnchor, constant: -8)
        ])
        
        // Ensure container clips to bounds and is fully opaque
        menuContainer.clipsToBounds = true
        
        // Add tap gesture to dismiss (only on background)
        let tapGesture = UITapGestureRecognizer(target: self, action: #selector(handleBackgroundTap(_:)))
        tapGesture.cancelsTouchesInView = false
        backgroundOverlay.addGestureRecognizer(tapGesture)
    }
    
    @objc private func reactionTouchDown(_ sender: UIButton) {
        // Enhanced touch feedback with haptics
        let impactFeedback = UIImpactFeedbackGenerator(style: .light)
        impactFeedback.impactOccurred()
        
        UIView.animate(withDuration: 0.15, delay: 0, usingSpringWithDamping: 0.6, initialSpringVelocity: 0.5, options: .curveEaseOut) {
            sender.transform = CGAffineTransform(scaleX: 0.8, y: 0.8)
            sender.alpha = 0.7
        }
    }
    
    @objc private func reactionTouchUp(_ sender: UIButton) {
        UIView.animate(withDuration: 0.3, delay: 0, usingSpringWithDamping: 0.5, initialSpringVelocity: 0.8, options: .curveEaseOut) {
            sender.transform = .identity
            sender.alpha = 1.0
        }
    }
    
    @objc private func reactionButtonTapped(_ sender: UIButton) {
        guard let emoji = sender.title(for: .normal),
              let message = currentMessage else { return }
        
        // Check if user already reacted with this emoji
        let reactionCounts = message.reactions
        let isCurrentlyReacted = reactionCounts.contains { $0.reaction == emoji && $0.reactedByMe }
        
        // Toggle reaction - restore message position first (Instagram behavior)
        restoreMessagePosition {
            self.delegate?.didToggleReaction(emoji, isCurrentlyReacted: isCurrentlyReacted)
        }
    }
    
    @objc private func plusButtonTapped(_ sender: UIButton) {
        // Show emoji picker - restore message position first
        restoreMessagePosition {
            self.delegate?.didSelectAddCustomReaction()
        }
    }
    
    private func restoreMessagePosition(completion: @escaping () -> Void) {
        // Restore message to original position (Instagram behavior)
        UIView.animate(withDuration: 0.2, animations: {
            self.messageCell?.transform = self.originalCellTransform
            // Unhighlight when restoring position
            self.messageCell?.unhighlightMessage()
        }) { _ in
            completion()
            self.dismiss()
        }
    }
    
    private func updateReactionButtonStates() {
        guard let message = currentMessage else { return }
        
        let reactionCounts = message.reactions
        
        // Update visual state of reaction buttons based on current reactions
        for (index, button) in reactionButtons.enumerated() {
            guard index < reactions.count else { break }
            let emoji = reactions[index]
            let isReacted = reactionCounts.contains { $0.reaction == emoji && $0.reactedByMe }
            
            // Visual feedback for reacted emojis
            if isReacted {
                button.alpha = 1.0
                button.transform = CGAffineTransform(scaleX: 1.1, y: 1.1)
            } else {
                button.alpha = 0.7
                button.transform = .identity
            }
        }
    }
    
    func configure(isMyMessage: Bool, isMediaOrFile: Bool = false) {
        self.isMyMessage = isMyMessage
        menuStackView.arrangedSubviews.forEach { $0.removeFromSuperview() }
        
        addSeparator()
        
        // Share
        addMenuItem(title: "Share", icon: "square.and.arrow.up", isDestructive: false) { [weak self] in
            self?.restoreMessagePosition {
                self?.delegate?.didSelectShare()
            }
        }
        
        // Only show Copy and Edit for text messages (not media/file) and only for own messages
        if !isMediaOrFile && isMyMessage {
            addSeparator()
            
            // Copy
            addMenuItem(title: "Copy", icon: "doc.on.doc", isDestructive: false) { [weak self] in
                self?.restoreMessagePosition {
                    self?.delegate?.didSelectCopy()
                }
            }
            
            addSeparator()
            
            // Edit
            addMenuItem(title: "Edit", icon: "pencil", isDestructive: false) { [weak self] in
                self?.restoreMessagePosition {
                    self?.delegate?.didSelectEdit()
                }
            }
        }
        
        addSeparator()
        
        // Info
        addMenuItem(title: "Info", icon: "info.circle", isDestructive: false) { [weak self] in
            self?.restoreMessagePosition {
                self?.delegate?.didSelectInfo()
            }
        }
        
        // Only show Delete for own messages
        if isMyMessage {
            addSeparator()
            
            // Delete (in red)
            addMenuItem(title: "Delete", icon: "trash", isDestructive: true) { [weak self] in
                self?.restoreMessagePosition {
                    self?.delegate?.didSelectDelete()
                }
            }
        }
    }
    
    private func addMenuItem(title: String, icon: String, isDestructive: Bool, action: @escaping () -> Void) {
        let button = UIButton(type: .system)
        button.translatesAutoresizingMaskIntoConstraints = false
        button.backgroundColor = .clear
        button.isOpaque = false
        button.contentHorizontalAlignment = .leading
        
        // Neutral color scheme - only red for destructive actions
        let actionColor: UIColor
        let iconColor: UIColor
        if isDestructive {
            actionColor = .systemRed
            iconColor = .systemRed
        } else {
            // Use neutral gray for all non-destructive actions
            actionColor = .label
            iconColor = .systemGray
        }
        
        // Icon container with subtle neutral background
        let iconContainer = UIView()
        iconContainer.translatesAutoresizingMaskIntoConstraints = false
        iconContainer.backgroundColor = UIColor.systemGray6
        iconContainer.layer.cornerRadius = 8
        
        // Icon
        let iconImageView = UIImageView(image: UIImage(systemName: icon))
        iconImageView.tintColor = iconColor
        iconImageView.contentMode = .scaleAspectFit
        iconImageView.translatesAutoresizingMaskIntoConstraints = false
        iconContainer.addSubview(iconImageView)
        
        // Title label with better typography
        let titleLabel = UILabel()
        titleLabel.text = title
        titleLabel.font = .systemFont(ofSize: 16, weight: .medium)
        titleLabel.textColor = actionColor
        titleLabel.textAlignment = .left
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        
        button.addSubview(iconContainer)
        button.addSubview(titleLabel)
        
        // Ensure button clips content
        button.clipsToBounds = true
        
        NSLayoutConstraint.activate([
            // Icon container - left side with padding
            iconContainer.leadingAnchor.constraint(equalTo: button.leadingAnchor, constant: 12),
            iconContainer.centerYAnchor.constraint(equalTo: button.centerYAnchor),
            iconContainer.widthAnchor.constraint(equalToConstant: 36),
            iconContainer.heightAnchor.constraint(equalToConstant: 36),
            
            // Icon inside container
            iconImageView.centerXAnchor.constraint(equalTo: iconContainer.centerXAnchor),
            iconImageView.centerYAnchor.constraint(equalTo: iconContainer.centerYAnchor),
            iconImageView.widthAnchor.constraint(equalToConstant: 20),
            iconImageView.heightAnchor.constraint(equalToConstant: 20),
            
            // Title label - left of icon container
            titleLabel.leadingAnchor.constraint(equalTo: iconContainer.trailingAnchor, constant: 14),
            titleLabel.centerYAnchor.constraint(equalTo: button.centerYAnchor),
            titleLabel.trailingAnchor.constraint(lessThanOrEqualTo: button.trailingAnchor, constant: -12),
            
            // Button height - more spacious
            button.heightAnchor.constraint(equalToConstant: 52)
        ])
        
        if #available(iOS 14.0, *) {
            button.addAction(UIAction { _ in action() }, for: .touchUpInside)
        } else {
            button.addTarget(self, action: #selector(menuItemTapped), for: .touchUpInside)
            objc_setAssociatedObject(button, "action", action, .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
        }
        
        // Add highlight effect
        button.addTarget(self, action: #selector(menuItemHighlight(_:)), for: [.touchDown, .touchDragInside])
        button.addTarget(self, action: #selector(menuItemUnhighlight(_:)), for: [.touchUpInside, .touchUpOutside, .touchCancel, .touchDragOutside])
        
        // Add to stack view - stack view will handle width automatically
        menuStackView.addArrangedSubview(button)
        
        // Ensure button fills stack view width completely (no extra spacing)
        button.leadingAnchor.constraint(equalTo: menuStackView.leadingAnchor).isActive = true
        button.trailingAnchor.constraint(equalTo: menuStackView.trailingAnchor).isActive = true
    }
    
    @objc private func menuItemHighlight(_ sender: UIButton) {
        // Enhanced highlight with scale and color animation
        UIView.animate(withDuration: 0.2, delay: 0, usingSpringWithDamping: 0.7, initialSpringVelocity: 0.5, options: .curveEaseOut) {
            sender.transform = CGAffineTransform(scaleX: 0.98, y: 0.98)
            sender.backgroundColor = UIColor.systemGray6.withAlphaComponent(0.5)
            
            // Animate icon container
            if let iconContainer = sender.subviews.first(where: { $0.subviews.count > 0 && $0.layer.cornerRadius == 8 }) {
                iconContainer.transform = CGAffineTransform(scaleX: 1.1, y: 1.1)
            }
        }
        
        // Haptic feedback
        let impactFeedback = UIImpactFeedbackGenerator(style: .light)
        impactFeedback.impactOccurred()
    }
    
    @objc private func menuItemUnhighlight(_ sender: UIButton) {
        UIView.animate(withDuration: 0.2, delay: 0, usingSpringWithDamping: 0.7, initialSpringVelocity: 0.5, options: .curveEaseOut) {
            sender.transform = .identity
            sender.backgroundColor = .clear
            
            // Animate icon container back
            if let iconContainer = sender.subviews.first(where: { $0.subviews.count > 0 && $0.layer.cornerRadius == 8 }) {
                iconContainer.transform = .identity
            }
        }
    }
    
    @objc private func menuItemTapped(_ sender: UIButton) {
        if let action = objc_getAssociatedObject(sender, "action") as? () -> Void {
            action()
        }
    }
    
    private func addSeparator() {
        let separator = UIView()
        separator.backgroundColor = UIColor.separator.withAlphaComponent(0.3)
        separator.translatesAutoresizingMaskIntoConstraints = false
        separator.heightAnchor.constraint(equalToConstant: 1).isActive = true
        menuStackView.addArrangedSubview(separator)
        
        // Ensure separator spans full width with padding
        separator.leadingAnchor.constraint(equalTo: menuStackView.leadingAnchor, constant: 12).isActive = true
        separator.trailingAnchor.constraint(equalTo: menuStackView.trailingAnchor, constant: -12).isActive = true
    }
    
    func show(in view: UIView, aboveMessageFrame messageFrame: CGRect, isOutgoing: Bool, messageCell: MessageBubbleCell, inputContainer: UIView? = nil, message: BaseMessage? = nil) {
        // Validate frame
        guard messageFrame.width > 0 && messageFrame.height > 0 else {
            return
        }
        
        self.messageCell = messageCell
        self.currentMessage = message
        originalCellTransform = messageCell.transform
        
        // Update reaction button states based on current reactions
        updateReactionButtonStates()
        
        view.addSubview(self)
        translatesAutoresizingMaskIntoConstraints = false
        
        NSLayoutConstraint.activate([
            topAnchor.constraint(equalTo: view.topAnchor),
            leadingAnchor.constraint(equalTo: view.leadingAnchor),
            trailingAnchor.constraint(equalTo: view.trailingAnchor),
            bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
        
        // Calculate menu height based on stack view content
        // Count buttons and separators
        var buttonCount = 0
        var separatorCount = 0
        for subview in menuStackView.arrangedSubviews {
            if subview is UIButton {
                buttonCount += 1
            } else {
                separatorCount += 1
            }
        }
        
        // Calculate height: buttons (52pt each) + separators (1pt each) + padding (16pt total)
        var menuHeight = CGFloat(buttonCount) * 52.0 + CGFloat(separatorCount) * 1.0 + 16.0
        
        // Ensure minimum height to avoid constraint conflicts
        menuHeight = max(menuHeight, 1)
        
        // Calculate menu width based on content
        // Measure each menu item's content to find the widest one
        var maxMenuItemWidth: CGFloat = 0
        let iconContainerWidth: CGFloat = 36 // Icon container width
        let iconLabelSpacing: CGFloat = 14 // Spacing between icon container and label
        let leadingPadding: CGFloat = 12 // Leading padding
        let trailingPadding: CGFloat = 12 // Trailing padding
        
        // Create a temporary label to measure text widths
        let tempLabel = UILabel()
        tempLabel.font = .systemFont(ofSize: 16, weight: .medium)
        
        for subview in menuStackView.arrangedSubviews {
            if let button = subview as? UIButton {
                // Find the title label in the button
                var labelText: String = ""
                for subview in button.subviews {
                    if let label = subview as? UILabel {
                        labelText = label.text ?? ""
                        break
                    }
                }
                
                // Measure the text width
                tempLabel.text = labelText
                tempLabel.sizeToFit()
                let textWidth = tempLabel.frame.width
                
                // Calculate total width: icon container + spacing + text + padding
                let itemWidth = leadingPadding + iconContainerWidth + iconLabelSpacing + textWidth + trailingPadding
                maxMenuItemWidth = max(maxMenuItemWidth, itemWidth)
            }
        }
        
        // Menu width = widest item width (already includes padding)
        // Add a small buffer to ensure content fits comfortably
        let menuWidth = maxMenuItemWidth + 4
        
        // Get actual input container bottom boundary
        var inputContainerBottom: CGFloat
        if let inputContainer = inputContainer {
            let inputFrame = inputContainer.convert(inputContainer.bounds, to: view)
            inputContainerBottom = inputFrame.minY
        } else {
            // Fallback: estimate based on safe area
            inputContainerBottom = view.bounds.height - view.safeAreaInsets.bottom - 50
        }
        
        let safeAreaTop = view.safeAreaInsets.top
        let screenTop = safeAreaTop + 8
        let screenBottom = inputContainerBottom - 8
        
        // Constants
        let reactionsHeight: CGFloat = 48 // Reduced height to fit 36pt buttons with padding
        let reactionsWidth: CGFloat = 280
        let spacing: CGFloat = 8 // 8px spacing as requested
        
        // Calculate available space
        let spaceBelow = screenBottom - messageFrame.maxY
        let spaceAbove = messageFrame.minY - screenTop
        let spaceNeededBelow = menuHeight + spacing
        let spaceNeededAbove = reactionsHeight + spacing
        
        var reactionsX = messageFrame.midX - reactionsWidth / 2
        let minX: CGFloat = 16
        let maxX = view.bounds.width - 16
        
        // Clamp reactions horizontally
        reactionsX = max(minX, min(reactionsX, maxX - reactionsWidth))
        
        // Determine reactions and menu positions
        var reactionsY: CGFloat
        var menuY: CGFloat
        var messageMoveUp: CGFloat = 0
        
        // Check if there's enough space above the message for reactions
        if spaceAbove >= spaceNeededAbove {
            // Enough space above: reactions go 8px above message
            reactionsY = messageFrame.minY - reactionsHeight - spacing
            
            // Check if there's enough space below for menu
            if spaceBelow >= spaceNeededBelow {
                // Enough space above and below:
                // - Reactions: 8px above message
                // - Menu: 8px below message
                menuY = messageFrame.maxY + spacing
                messageMoveUp = 0
            } else {
                // Space above but not below:
                // - Reactions: 8px above message
                // - Menu: 8px above reactions (ensure no overlap)
                menuY = reactionsY - menuHeight - spacing
                // Ensure menu doesn't overlap with reactions
                if menuY + menuHeight > reactionsY - spacing {
                    menuY = reactionsY - menuHeight - spacing
                }
                menuY = max(screenTop + 8, menuY)
                messageMoveUp = 0
            }
        } else {
            // No space above: reactions go 8px below message
            reactionsY = messageFrame.maxY + spacing
            
            // Menu goes 8px below reactions (ensure no overlap)
            menuY = reactionsY + reactionsHeight + spacing
            
            // Ensure menu doesn't go off screen at bottom
            menuY = min(menuY, screenBottom - menuHeight - 8)
            
            // If menu was constrained, adjust reactions to prevent overlap
            if menuY < reactionsY + reactionsHeight + spacing {
                reactionsY = menuY - reactionsHeight - spacing
            }
            
            // Double-check: ensure menu never overlaps reactions
            if menuY < reactionsY + reactionsHeight + spacing {
                menuY = reactionsY + reactionsHeight + spacing
            }
            
            messageMoveUp = 0
        }
        
        // Final checks: ensure both are visible and never overlap
        reactionsY = max(screenTop, reactionsY)
        menuY = max(screenTop + 8, min(menuY, screenBottom - menuHeight - 8))
        
        // Final overlap check: if menu is above reactions, ensure proper spacing
        if menuY < reactionsY {
            if menuY + menuHeight > reactionsY - spacing {
                menuY = reactionsY - menuHeight - spacing
            }
        } else if menuY >= reactionsY && menuY < reactionsY + reactionsHeight {
            // Menu is overlapping reactions - move it below
            menuY = reactionsY + reactionsHeight + spacing
        }
        
        // Horizontal menu positioning
        var menuX: CGFloat
        if isOutgoing {
            menuX = messageFrame.maxX - menuWidth
        } else {
            menuX = messageFrame.minX
        }
        menuX = max(minX, min(menuX, maxX - menuWidth))
        
        // Set frames
        let reactionsFrame = CGRect(x: reactionsX, y: reactionsY, width: reactionsWidth, height: reactionsHeight)
        reactionsContainer.removeFromSuperview()
        reactionsContainer.removeConstraints(reactionsContainer.constraints)
        reactionsContainer.translatesAutoresizingMaskIntoConstraints = true
        reactionsContainer.frame = reactionsFrame
        addSubview(reactionsContainer)
        
        // Update gradient layer frame
        DispatchQueue.main.async {
            if let gradientLayer = self.reactionsContainer.layer.sublayers?.first(where: { $0 is CAGradientLayer }) as? CAGradientLayer {
                gradientLayer.frame = self.reactionsContainer.bounds
            }
        }
        
        let menuFrame = CGRect(x: menuX, y: menuY, width: menuWidth, height: menuHeight)
        
        // Remove from superview and clear all constraints before setting frame
        menuContainer.removeFromSuperview()
        menuContainer.removeConstraints(menuContainer.constraints)
        
        // Also remove stack view constraints since we're switching to frame-based layout
        menuStackView.removeConstraints(menuStackView.constraints)
        
        // Disable auto layout and use frame-based layout for container
        menuContainer.translatesAutoresizingMaskIntoConstraints = true
        
        // Set the frame
        menuContainer.frame = menuFrame
        
        // Update gradient layer frame
        DispatchQueue.main.async {
            if let gradientLayer = self.menuContainer.layer.sublayers?.first as? CAGradientLayer {
                gradientLayer.frame = self.menuContainer.bounds
            }
        }
        
        // Add back to view hierarchy
        addSubview(menuContainer)
        
        // Set stack view frame to fill container (frame-based layout)
        menuStackView.translatesAutoresizingMaskIntoConstraints = true
        // Stack view height = total height minus padding (8pt top + 8pt bottom)
        let stackViewHeight = menuHeight - 16.0
        menuStackView.frame = CGRect(x: 0, y: 8, width: menuContainer.bounds.width, height: max(stackViewHeight, 0))
        
        // Animate with enhanced spring physics
        // Background overlay stays transparent (no animation needed)
        reactionsContainer.transform = CGAffineTransform(scaleX: 0.6, y: 0.6).concatenating(CGAffineTransform(translationX: 0, y: 10))
        reactionsContainer.alpha = 0
        menuContainer.transform = CGAffineTransform(scaleX: 0.9, y: 0.9).concatenating(CGAffineTransform(translationX: 0, y: -20))
        menuContainer.alpha = 0
        
        // Ensure menu container styling - more opaque
        menuContainer.backgroundColor = UIColor.white.withAlphaComponent(0.98)
        
        // Staggered animation for more dynamic feel
        UIView.animate(withDuration: 0.4, delay: 0, usingSpringWithDamping: 0.7, initialSpringVelocity: 0.8, options: .curveEaseOut) {
            // Move message up if needed (only when menu is above reactions)
            if messageMoveUp > 0 {
                messageCell.transform = CGAffineTransform(translationX: 0, y: -messageMoveUp)
            }
            self.reactionsContainer.transform = .identity
            self.reactionsContainer.alpha = 1
        }
        
        UIView.animate(withDuration: 0.5, delay: 0.1, usingSpringWithDamping: 0.75, initialSpringVelocity: 0.6, options: .curveEaseOut) {
            self.menuContainer.transform = .identity
            self.menuContainer.alpha = 1.0
        }
    }
    
    @objc private func handleBackgroundTap(_ gesture: UITapGestureRecognizer) {
        let location = gesture.location(in: self)
        if !reactionsContainer.frame.contains(location) && !menuContainer.frame.contains(location) {
            dismiss()
        }
    }
    
    @objc private func dismiss() {
        // Enhanced dismiss animation with spring physics
        UIView.animate(withDuration: 0.3, delay: 0, usingSpringWithDamping: 0.8, initialSpringVelocity: 0.5, options: .curveEaseOut, animations: {
            // Background overlay is transparent, no need to animate
            self.reactionsContainer.transform = CGAffineTransform(scaleX: 0.6, y: 0.6).concatenating(CGAffineTransform(translationX: 0, y: 10))
            self.reactionsContainer.alpha = 0
            self.menuContainer.transform = CGAffineTransform(scaleX: 0.9, y: 0.9).concatenating(CGAffineTransform(translationX: 0, y: -20))
            self.menuContainer.alpha = 0
            // Restore message to original position
            self.messageCell?.transform = self.originalCellTransform
            // Unhighlight the message
            self.messageCell?.unhighlightMessage()
        }) { _ in
            self.removeFromSuperview()
            // Call dismiss callback to restore faded messages
            self.onDismiss?()
        }
    }
}
