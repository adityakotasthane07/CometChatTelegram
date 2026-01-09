//
//  SwipeToReplyHandler.swift
//  CometChatTelegram
//
//  Instagram-style swipe-to-reply gesture handler
//  Handles horizontal swipe gestures while preserving vertical scrolling
//

import UIKit
import CometChatSDK

/// Protocol for handling swipe-to-reply actions
protocol SwipeToReplyDelegate: AnyObject {
    /// Called when user swipes past threshold to reply
    /// - Parameter message: The message that was swiped
    func didSwipeToReply(message: BaseMessage)
}

/// Handles swipe-to-reply gesture logic
/// Manages gesture recognition, threshold detection, and animations
class SwipeToReplyHandler {
    
    // MARK: - Configuration
    
    /// Threshold distance (in points) to trigger reply
    /// Instagram uses ~70pt, we'll use 70pt for consistency
    private let replyThreshold: CGFloat = 70.0
    
    /// Maximum allowed swipe distance (prevents over-swiping)
    private let maxSwipeDistance: CGFloat = 100.0
    
    /// Minimum horizontal velocity to trigger reply even if threshold not fully crossed
    private let velocityThreshold: CGFloat = 500.0
    
    /// Animation duration for spring-back
    private let animationDuration: TimeInterval = 0.3
    
    /// Spring damping for smooth animation
    private let springDamping: CGFloat = 0.8
    
    /// Initial spring velocity
    private let springVelocity: CGFloat = 0.5
    
    // MARK: - State
    
    /// Current translation during gesture
    private var currentTranslation: CGFloat = 0.0
    
    /// Whether gesture is currently active
    private var isGestureActive: Bool = false
    
    /// Whether reply threshold has been crossed
    private var hasCrossedThreshold: Bool = false
    
    /// Weak reference to delegate
    weak var delegate: SwipeToReplyDelegate?
    
    /// Current message being swiped (set by cell)
    var currentMessage: BaseMessage?
    
    // MARK: - Gesture Setup
    
    /// Creates and configures pan gesture recognizer for swipe-to-reply
    /// - Parameter target: Target object for gesture actions
    /// - Returns: Configured UIPanGestureRecognizer
    func createPanGestureRecognizer(target: Any, action: Selector) -> UIPanGestureRecognizer {
        let panGesture = UIPanGestureRecognizer(target: target, action: action)
        panGesture.delegate = target as? UIGestureRecognizerDelegate
        return panGesture
    }
    
    // MARK: - Gesture Handling
    
    /// Handles pan gesture for swipe-to-reply
    /// - Parameters:
    ///   - gesture: The pan gesture recognizer
    ///   - contentView: The view that moves (message content container)
    ///   - replyIconView: The reply icon that appears behind
    ///   - isOutgoing: Whether message is outgoing (affects swipe direction)
    func handlePanGesture(
        _ gesture: UIPanGestureRecognizer,
        contentView: UIView,
        replyIconView: UIView,
        isOutgoing: Bool
    ) {
        let translation = gesture.translation(in: gesture.view)
        let velocity = gesture.velocity(in: gesture.view)
        
        switch gesture.state {
        case .began:
            handleGestureBegan(contentView: contentView, replyIconView: replyIconView)
            
        case .changed:
            // Only process horizontal movement
            let horizontalTranslation = translation.x
            
            // Determine swipe direction based on message type
            // Outgoing messages: swipe left (negative) to reply
            // Incoming messages: swipe right (positive) to reply
            let allowedDirection: CGFloat = isOutgoing ? -1.0 : 1.0
            let directionalTranslation = horizontalTranslation * allowedDirection
            
            // Only process if swiping in correct direction
            guard directionalTranslation > 0 else {
                // Reset if swiping wrong direction
                resetSwipeState(contentView: contentView, replyIconView: replyIconView, animated: false)
                return
            }
            
            // Clamp translation to max distance
            let clampedTranslation = min(directionalTranslation, maxSwipeDistance)
            currentTranslation = clampedTranslation
            
            // Update content view position
            updateContentViewPosition(
                contentView: contentView,
                translation: clampedTranslation * allowedDirection,
                replyIconView: replyIconView
            )
            
            // Check if threshold crossed
            let crossedThreshold = clampedTranslation >= replyThreshold
            if crossedThreshold != hasCrossedThreshold {
                hasCrossedThreshold = crossedThreshold
                updateReplyIconState(replyIconView: replyIconView, isActive: crossedThreshold)
                
                // Haptic feedback when crossing threshold
                if crossedThreshold {
                    let impactFeedback = UIImpactFeedbackGenerator(style: .light)
                    impactFeedback.impactOccurred()
                }
            }
            
        case .ended, .cancelled:
            handleGestureEnded(
                gesture: gesture,
                contentView: contentView,
                replyIconView: replyIconView,
                velocity: velocity,
                isOutgoing: isOutgoing
            )
            
        default:
            break
        }
    }
    
    // MARK: - Private Helpers
    
    /// Handles gesture began state
    private func handleGestureBegan(contentView: UIView, replyIconView: UIView) {
        isGestureActive = true
        hasCrossedThreshold = false
        currentTranslation = 0.0
        
        // Show reply icon (will fade in as we swipe)
        replyIconView.alpha = 0
        replyIconView.isHidden = false
    }
    
    /// Updates content view position during swipe
    private func updateContentViewPosition(
        contentView: UIView,
        translation: CGFloat,
        replyIconView: UIView
    ) {
        // Move content view horizontally
        contentView.transform = CGAffineTransform(translationX: translation, y: 0)
        
        // Calculate progress (0.0 to 1.0) for icon animation
        let progress = min(abs(translation) / replyThreshold, 1.0)
        
        // Animate reply icon: fade in and scale up as we approach threshold
        let iconAlpha = progress * 0.9 // Max 90% opacity for subtle effect
        let iconScale = 0.5 + (progress * 0.5) // Scale from 0.5x to 1.0x
        
        replyIconView.alpha = iconAlpha
        replyIconView.transform = CGAffineTransform(scaleX: iconScale, y: iconScale)
    }
    
    /// Updates reply icon visual state
    private func updateReplyIconState(replyIconView: UIView, isActive: Bool) {
        // Animate icon to active state (slightly larger, more opaque)
        UIView.animate(withDuration: 0.15, delay: 0, options: .curveEaseOut) {
            if isActive {
                replyIconView.alpha = 1.0
                replyIconView.transform = CGAffineTransform(scaleX: 1.1, y: 1.1)
            } else {
                // Will be updated by updateContentViewPosition
            }
        }
    }
    
    /// Handles gesture ended/cancelled state
    private func handleGestureEnded(
        gesture: UIPanGestureRecognizer,
        contentView: UIView,
        replyIconView: UIView,
        velocity: CGPoint,
        isOutgoing: Bool
    ) {
        let shouldTriggerReply: Bool
        
        // Determine if we should trigger reply based on:
        // 1. Threshold crossed, OR
        // 2. High velocity in correct direction
        let horizontalVelocity = velocity.x
        let directionalVelocity = isOutgoing ? -horizontalVelocity : horizontalVelocity
        
        if hasCrossedThreshold {
            // Threshold crossed - definitely trigger
            shouldTriggerReply = true
        } else if directionalVelocity > velocityThreshold && currentTranslation > replyThreshold * 0.5 {
            // High velocity and at least 50% to threshold - trigger
            shouldTriggerReply = true
        } else {
            // Not enough - spring back
            shouldTriggerReply = false
        }
        
        if shouldTriggerReply {
            // Trigger reply with animation
            triggerReply(
                contentView: contentView,
                replyIconView: replyIconView,
                isOutgoing: isOutgoing
            )
        } else {
            // Spring back to original position
            resetSwipeState(contentView: contentView, replyIconView: replyIconView, animated: true)
        }
        
        // Reset state
        isGestureActive = false
        currentTranslation = 0.0
        hasCrossedThreshold = false
    }
    
    /// Triggers reply action with animation
    private func triggerReply(
        contentView: UIView,
        replyIconView: UIView,
        isOutgoing: Bool
    ) {
        // Haptic feedback for reply trigger
        let impactFeedback = UIImpactFeedbackGenerator(style: .medium)
        impactFeedback.impactOccurred()
        
        // Animate content view back to original position
        UIView.animate(
            withDuration: animationDuration,
            delay: 0,
            usingSpringWithDamping: springDamping,
            initialSpringVelocity: springVelocity,
            options: .curveEaseOut
        ) {
            contentView.transform = .identity
            replyIconView.alpha = 0
            replyIconView.transform = CGAffineTransform(scaleX: 0.5, y: 0.5)
        } completion: { [weak self] _ in
            replyIconView.isHidden = true
            
            // Call delegate after animation completes
            if let message = self?.currentMessage {
                self?.delegate?.didSwipeToReply(message: message)
            }
        }
    }
    
    /// Resets swipe state (springs back)
    private func resetSwipeState(
        contentView: UIView,
        replyIconView: UIView,
        animated: Bool
    ) {
        if animated {
            UIView.animate(
                withDuration: animationDuration,
                delay: 0,
                usingSpringWithDamping: springDamping,
                initialSpringVelocity: springVelocity,
                options: .curveEaseOut
            ) {
                contentView.transform = .identity
                replyIconView.alpha = 0
                replyIconView.transform = CGAffineTransform(scaleX: 0.5, y: 0.5)
            } completion: { _ in
                replyIconView.isHidden = true
            }
        } else {
            contentView.transform = .identity
            replyIconView.alpha = 0
            replyIconView.transform = CGAffineTransform(scaleX: 0.5, y: 0.5)
            replyIconView.isHidden = true
        }
    }
    
    /// Resets handler state (call in prepareForReuse)
    func reset() {
        isGestureActive = false
        currentTranslation = 0.0
        hasCrossedThreshold = false
        currentMessage = nil
    }
}
