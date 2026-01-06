//
//  MessageActionMenuView.swift
//  CometChatTelegram
//
//  Created by Aditya
//

import UIKit
import CometChatSDK

protocol MessageActionMenuDelegate: AnyObject {
    func didSelectReplyInThread()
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
        
        // Background dimming overlay (Telegram style)
        backgroundOverlay.backgroundColor = UIColor.black.withAlphaComponent(0.3)
        backgroundOverlay.translatesAutoresizingMaskIntoConstraints = false
        addSubview(backgroundOverlay)
        
        NSLayoutConstraint.activate([
            backgroundOverlay.topAnchor.constraint(equalTo: topAnchor),
            backgroundOverlay.leadingAnchor.constraint(equalTo: leadingAnchor),
            backgroundOverlay.trailingAnchor.constraint(equalTo: trailingAnchor),
            backgroundOverlay.bottomAnchor.constraint(equalTo: bottomAnchor)
        ])
        
        // Reactions picker - Telegram/Instagram style capsule
        reactionsContainer.translatesAutoresizingMaskIntoConstraints = true
        reactionsContainer.backgroundColor = UIColor(white: 0.98, alpha: 0.95)
        reactionsContainer.layer.cornerRadius = 24
        reactionsContainer.layer.shadowColor = UIColor.black.cgColor
        reactionsContainer.layer.shadowOffset = CGSize(width: 0, height: 2)
        reactionsContainer.layer.shadowRadius = 10
        reactionsContainer.layer.shadowOpacity = 0.2
        
        let reactionsStack = UIStackView()
        reactionsStack.translatesAutoresizingMaskIntoConstraints = false
        reactionsStack.axis = .horizontal
        reactionsStack.spacing = 6
        reactionsStack.alignment = .center
        reactionsStack.distribution = .fill
        reactionsStack.isLayoutMarginsRelativeArrangement = true
        reactionsStack.layoutMargins = UIEdgeInsets(top: 8, left: 12, bottom: 8, right: 12)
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
                button.widthAnchor.constraint(equalToConstant: 40),
                button.heightAnchor.constraint(equalToConstant: 40)
            ])
        }
        
        // Plus button for more reactions - clearly visible
        let plusButton = UIButton(type: .system)
        plusButton.setTitle("+", for: .normal)
        plusButton.titleLabel?.font = .systemFont(ofSize: 24, weight: .bold)
        plusButton.setTitleColor(.systemBlue, for: .normal)
        plusButton.backgroundColor = UIColor.systemBlue.withAlphaComponent(0.2)
        plusButton.layer.cornerRadius = 20
        plusButton.layer.borderWidth = 1.5
        plusButton.layer.borderColor = UIColor.systemBlue.cgColor
        plusButton.translatesAutoresizingMaskIntoConstraints = false
        plusButton.addTarget(self, action: #selector(plusButtonTapped(_:)), for: .touchUpInside)
        plusButton.addTarget(self, action: #selector(reactionTouchDown(_:)), for: [.touchDown, .touchDragInside])
        plusButton.addTarget(self, action: #selector(reactionTouchUp(_:)), for: [.touchUpInside, .touchUpOutside, .touchCancel, .touchDragOutside])
        reactionsStack.addArrangedSubview(plusButton)
        
        NSLayoutConstraint.activate([
            reactionsStack.topAnchor.constraint(equalTo: reactionsContainer.topAnchor),
            reactionsStack.leadingAnchor.constraint(equalTo: reactionsContainer.leadingAnchor),
            reactionsStack.trailingAnchor.constraint(equalTo: reactionsContainer.trailingAnchor),
            reactionsStack.bottomAnchor.constraint(equalTo: reactionsContainer.bottomAnchor),
            
            plusButton.widthAnchor.constraint(equalToConstant: 40),
            plusButton.heightAnchor.constraint(equalToConstant: 40)
        ])
        
        // Menu container - Telegram style dropdown
        menuContainer.translatesAutoresizingMaskIntoConstraints = true
        // Use white background to ensure full opacity and proper coverage
        menuContainer.backgroundColor = UIColor.white
        menuContainer.alpha = 1.0 // Ensure full opacity
        menuContainer.layer.cornerRadius = 14
        menuContainer.layer.shadowColor = UIColor.black.cgColor
        menuContainer.layer.shadowOffset = CGSize(width: 0, height: 4)
        menuContainer.layer.shadowRadius = 16
        menuContainer.layer.shadowOpacity = 0.3
        menuContainer.isOpaque = true // Ensure the view is opaque
        menuContainer.layer.masksToBounds = false // Allow shadow to show
        
        menuStackView.translatesAutoresizingMaskIntoConstraints = false
        menuStackView.axis = .vertical
        menuStackView.spacing = 0
        menuStackView.distribution = .fill
        menuStackView.alignment = .fill
        menuContainer.addSubview(menuStackView)
        
        NSLayoutConstraint.activate([
            menuStackView.topAnchor.constraint(equalTo: menuContainer.topAnchor),
            menuStackView.leadingAnchor.constraint(equalTo: menuContainer.leadingAnchor),
            menuStackView.trailingAnchor.constraint(equalTo: menuContainer.trailingAnchor),
            menuStackView.bottomAnchor.constraint(equalTo: menuContainer.bottomAnchor)
        ])
        
        // Ensure container clips to bounds and is fully opaque
        menuContainer.clipsToBounds = true
        
        // Add tap gesture to dismiss (only on background)
        let tapGesture = UITapGestureRecognizer(target: self, action: #selector(handleBackgroundTap(_:)))
        tapGesture.cancelsTouchesInView = false
        backgroundOverlay.addGestureRecognizer(tapGesture)
    }
    
    @objc private func reactionTouchDown(_ sender: UIButton) {
        UIView.animate(withDuration: 0.1) {
            sender.transform = CGAffineTransform(scaleX: 0.85, y: 0.85)
        }
    }
    
    @objc private func reactionTouchUp(_ sender: UIButton) {
        UIView.animate(withDuration: 0.2, delay: 0, usingSpringWithDamping: 0.6, initialSpringVelocity: 0.5, options: .curveEaseOut) {
            sender.transform = .identity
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
    
    func configure(isMyMessage: Bool) {
        self.isMyMessage = isMyMessage
        menuStackView.arrangedSubviews.forEach { $0.removeFromSuperview() }
        
        // Reply in Thread
        addMenuItem(title: "Reply in Thread", icon: "arrow.turn.down.right", isDestructive: false) { [weak self] in
            self?.restoreMessagePosition {
                self?.delegate?.didSelectReplyInThread()
            }
        }
        
        addSeparator()
        
        // Share
        addMenuItem(title: "Share", icon: "square.and.arrow.up", isDestructive: false) { [weak self] in
            self?.restoreMessagePosition {
                self?.delegate?.didSelectShare()
            }
        }
        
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
        
        addSeparator()
        
        // Info
        addMenuItem(title: "Info", icon: "info.circle", isDestructive: false) { [weak self] in
            self?.restoreMessagePosition {
                self?.delegate?.didSelectInfo()
            }
        }
        
        addSeparator()
        
        // Delete (in red)
        addMenuItem(title: "Delete", icon: "trash", isDestructive: true) { [weak self] in
            self?.restoreMessagePosition {
                self?.delegate?.didSelectDelete()
            }
        }
    }
    
    private func addMenuItem(title: String, icon: String, isDestructive: Bool, action: @escaping () -> Void) {
        let button = UIButton(type: .system)
        button.translatesAutoresizingMaskIntoConstraints = false
        button.backgroundColor = .clear
        button.isOpaque = false // Buttons can be transparent, container provides background
        button.contentHorizontalAlignment = .leading
        
        // Title label
        let titleLabel = UILabel()
        titleLabel.text = title
        titleLabel.font = .systemFont(ofSize: 17)
        titleLabel.textColor = isDestructive ? .systemRed : .label
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        
        // Icon
        let iconImageView = UIImageView(image: UIImage(systemName: icon))
        iconImageView.tintColor = isDestructive ? .systemRed : .label
        iconImageView.contentMode = .scaleAspectFit
        iconImageView.translatesAutoresizingMaskIntoConstraints = false
        
        button.addSubview(titleLabel)
        button.addSubview(iconImageView)
        
        // Ensure button clips content
        button.clipsToBounds = true
        
        NSLayoutConstraint.activate([
            // Title label - properly constrained to not overflow
            titleLabel.leadingAnchor.constraint(equalTo: button.leadingAnchor, constant: 16),
            titleLabel.centerYAnchor.constraint(equalTo: button.centerYAnchor),
            titleLabel.trailingAnchor.constraint(lessThanOrEqualTo: iconImageView.leadingAnchor, constant: -12),
            
            // Icon - fixed position on right
            iconImageView.trailingAnchor.constraint(equalTo: button.trailingAnchor, constant: -16),
            iconImageView.centerYAnchor.constraint(equalTo: button.centerYAnchor),
            iconImageView.widthAnchor.constraint(equalToConstant: 22),
            iconImageView.heightAnchor.constraint(equalToConstant: 22),
            
            // Button height
            button.heightAnchor.constraint(equalToConstant: 44)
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
        
        // Ensure button fills stack view width
        button.leadingAnchor.constraint(equalTo: menuStackView.leadingAnchor).isActive = true
        button.trailingAnchor.constraint(equalTo: menuStackView.trailingAnchor).isActive = true
    }
    
    @objc private func menuItemHighlight(_ sender: UIButton) {
        UIView.animate(withDuration: 0.15) {
            sender.backgroundColor = UIColor.systemGray6
        }
    }
    
    @objc private func menuItemUnhighlight(_ sender: UIButton) {
        UIView.animate(withDuration: 0.15) {
            sender.backgroundColor = .clear
        }
    }
    
    @objc private func menuItemTapped(_ sender: UIButton) {
        if let action = objc_getAssociatedObject(sender, "action") as? () -> Void {
            action()
        }
    }
    
    private func addSeparator() {
        let separator = UIView()
        separator.backgroundColor = .separator
        separator.translatesAutoresizingMaskIntoConstraints = false
        separator.heightAnchor.constraint(equalToConstant: 0.5).isActive = true
        menuStackView.addArrangedSubview(separator)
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
        
        // Force layout
        view.layoutIfNeeded()
        self.layoutIfNeeded()
        
        // Calculate menu height
        var menuHeight: CGFloat = 0
        for subview in menuStackView.arrangedSubviews {
            if let button = subview as? UIButton {
                menuHeight += 44
            } else {
                menuHeight += 0.5
            }
        }
        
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
        let reactionsHeight: CGFloat = 56
        let reactionsWidth: CGFloat = 280
        let menuWidth: CGFloat = 240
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
                // - Menu: 8px above reactions
                menuY = reactionsY - menuHeight - spacing
                menuY = max(screenTop + 8, menuY)
                messageMoveUp = 0
            }
        } else {
            // No space above: reactions go 8px below message
            reactionsY = messageFrame.maxY + spacing
            
            // Menu goes 8px below reactions
            menuY = reactionsY + reactionsHeight + spacing
            
            // Ensure menu doesn't go off screen at bottom
            menuY = min(menuY, screenBottom - menuHeight - 8)
            
            // If menu was constrained, adjust reactions
            if menuY < reactionsY + reactionsHeight + spacing {
                reactionsY = menuY - reactionsHeight - spacing
            }
            
            messageMoveUp = 0
        }
        
        // Final checks: ensure both are visible
        reactionsY = max(screenTop, reactionsY)
        menuY = max(screenTop + 8, min(menuY, screenBottom - menuHeight - 8))
        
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
        
        let menuFrame = CGRect(x: menuX, y: menuY, width: menuWidth, height: menuHeight)
        menuContainer.removeFromSuperview()
        menuContainer.removeConstraints(menuContainer.constraints)
        menuContainer.translatesAutoresizingMaskIntoConstraints = true
        menuContainer.frame = menuFrame
        addSubview(menuContainer)
        
        // Animate
        backgroundOverlay.alpha = 0
        reactionsContainer.transform = CGAffineTransform(scaleX: 0.7, y: 0.7)
        reactionsContainer.alpha = 0
        menuContainer.transform = CGAffineTransform(translationX: 0, y: -15)
        menuContainer.alpha = 0
        
        // Ensure menu container is fully opaque before animation
        menuContainer.backgroundColor = UIColor.white
        menuContainer.isOpaque = true
        
        // Smooth animation with message movement if needed
        UIView.animate(withDuration: 0.3, delay: 0, usingSpringWithDamping: 0.75, initialSpringVelocity: 0.8, options: .curveEaseOut) {
            self.backgroundOverlay.alpha = 1
            // Move message up if needed (only when menu is above reactions)
            if messageMoveUp > 0 {
                messageCell.transform = CGAffineTransform(translationX: 0, y: -messageMoveUp)
            }
            self.reactionsContainer.transform = .identity
            self.reactionsContainer.alpha = 1
            self.menuContainer.transform = .identity
            self.menuContainer.alpha = 1.0 // Ensure full opacity
            // Ensure background remains fully opaque
            self.menuContainer.backgroundColor = UIColor.white
        }
    }
    
    @objc private func handleBackgroundTap(_ gesture: UITapGestureRecognizer) {
        let location = gesture.location(in: self)
        if !reactionsContainer.frame.contains(location) && !menuContainer.frame.contains(location) {
            dismiss()
        }
    }
    
    @objc private func dismiss() {
        // Instagram behavior: Restore message to original position when dismissing
        UIView.animate(withDuration: 0.25, delay: 0, usingSpringWithDamping: 0.8, initialSpringVelocity: 0.5, options: .curveEaseOut, animations: {
            self.backgroundOverlay.alpha = 0
            self.reactionsContainer.transform = CGAffineTransform(scaleX: 0.7, y: 0.7)
            self.reactionsContainer.alpha = 0
            self.menuContainer.transform = CGAffineTransform(translationX: 0, y: -15)
            self.menuContainer.alpha = 0
            // Restore message to original position (Instagram behavior)
            self.messageCell?.transform = self.originalCellTransform
        }) { _ in
            self.removeFromSuperview()
        }
    }
}
