//
//  MessageDeleteAnimator.swift
//  CometChatTelegram
//
//  Telegram-style "delta / Thanos snap" delete animation
//  Breaks message into particles and animates them away
//

import UIKit

/// Reusable animator for Telegram-style message deletion
/// Creates particle-based animation by breaking message snapshot into small pieces
class MessageDeleteAnimator {
    
    // MARK: - Configuration
    
    /// Particle size in points (4-6px as per requirements)
    private let particleSize: CGFloat = 5.0
    
    /// Animation duration (matches Telegram's feel)
    private let animationDuration: TimeInterval = 0.4
    
    /// Direction multiplier for particle movement
    /// Positive = right (outgoing), Negative = left (incoming)
    private let directionalMultiplier: CGFloat
    
    /// Container view to hold particles (added to cell's superview)
    private weak var containerView: UIView?
    
    /// Array to hold particle views for cleanup
    private var particleViews: [UIView] = []
    
    // MARK: - Initialization
    
    /// Initialize animator with message direction
    /// - Parameter isOutgoing: true for sent messages (animates right), false for received (animates left)
    init(isOutgoing: Bool) {
        // Outgoing messages animate to the right, incoming to the left
        self.directionalMultiplier = isOutgoing ? 1.0 : -1.0
    }
    
    // MARK: - Public API
    
    /// Animate deletion by breaking message into particles
    /// - Parameters:
    ///   - sourceView: The view to animate (typically bubbleView or cell)
    ///   - completion: Called when animation completes
    func animateDeletion(sourceView: UIView, completion: @escaping () -> Void) {
        // Ensure layout is complete before snapshotting
        sourceView.layoutIfNeeded()
        
        // Get the container view - for table view cells, we need the window
        // Walk up the view hierarchy to find the window or table view
        var container: UIView? = sourceView.window
        
        // If no window, try to find table view or a suitable container
        if container == nil {
            var currentView: UIView? = sourceView
            while currentView != nil {
                if currentView is UITableView {
                    container = currentView
                    break
                }
                currentView = currentView?.superview
            }
        }
        
        // Final fallback: use the view's superview
        if container == nil {
            container = sourceView.superview
        }
        
        // If still no container, complete immediately
        guard let container = container else {
            print("⚠️ [DeleteAnimator] No container found for sourceView")
            sourceView.alpha = 0
            completion()
            return
        }
        
        self.containerView = container
        print("✅ [DeleteAnimator] Using container: \(type(of: container)), frame: \(container.bounds)")
        
        // Create snapshot of the view BEFORE hiding (critical!)
        // We need to capture the view while it's still visible
        guard let snapshot = createSnapshot(from: sourceView), snapshot.image != nil else {
            print("⚠️ [DeleteAnimator] Failed to create snapshot")
            // Hide and complete if snapshot fails
            sourceView.alpha = 0
            completion()
            return
        }
        
        // NOW hide source view (after snapshot is created)
        sourceView.alpha = 0
        
        // Convert snapshot frame to container coordinates
        let snapshotFrame = sourceView.convert(sourceView.bounds, to: container)
        
        // Validate frame is valid
        guard snapshotFrame.width > 0 && snapshotFrame.height > 0,
              snapshotFrame.width < 10000 && snapshotFrame.height < 10000 else {
            print("⚠️ [DeleteAnimator] Invalid frame: \(snapshotFrame)")
            completion()
            return
        }
        
        // Break snapshot into particles (don't add snapshot to view, just use it for extraction)
        let particles = breakIntoParticles(snapshot: snapshot, frame: snapshotFrame)
        
        print("✅ [DeleteAnimator] Created \(particles.count) particles for frame: \(snapshotFrame)")
        
        // Animate particles
        animateParticles(particles, completion: completion)
    }
    
    // MARK: - Private Helpers
    
    /// Create a snapshot of the source view
    /// Uses UIGraphicsImageRenderer for iOS 10+ compatibility and better performance
    private func createSnapshot(from view: UIView) -> UIImageView? {
        // Validate view has valid bounds
        guard view.bounds.width > 0 && view.bounds.height > 0 else {
            print("⚠️ [DeleteAnimator] View has invalid bounds: \(view.bounds)")
            return nil
        }
        
        // Render view to image for particle extraction
        // Using UIGraphicsImageRenderer for better performance and iOS 10+ compatibility
        let renderer = UIGraphicsImageRenderer(bounds: view.bounds)
        let image = renderer.image { context in
            // Ensure view is rendered correctly
            view.layer.render(in: context.cgContext)
        }
        
        // Validate image was created
        guard image.size.width > 0 && image.size.height > 0 else {
            print("⚠️ [DeleteAnimator] Failed to create image from view")
            return nil
        }
        
        return UIImageView(image: image)
    }
    
    /// Break snapshot into small particle views (4-6px pieces)
    /// - Parameters:
    ///   - snapshot: The snapshot image view
    ///   - frame: Frame of the snapshot in container coordinates
    /// - Returns: Array of particle views positioned correctly
    private func breakIntoParticles(snapshot: UIImageView, frame: CGRect) -> [UIView] {
        guard let image = snapshot.image else {
            print("⚠️ [DeleteAnimator] Snapshot has no image")
            return []
        }
        
        var particles: [UIView] = []
        let imageSize = image.size
        
        print("✅ [DeleteAnimator] Breaking image of size \(imageSize) into particles for frame \(frame)")
        
        // Calculate grid: how many particles fit in width/height
        // Use particleSize (5px) as target, but ensure we don't create too many particles
        // Limit to reasonable number for performance (max ~400 particles)
        let maxParticles = 400
        let targetParticlesPerRow = Int(ceil(frame.width / particleSize))
        let targetParticlesPerColumn = Int(ceil(frame.height / particleSize))
        let totalTargetParticles = targetParticlesPerRow * targetParticlesPerColumn
        
        // Scale down particle count if too many (maintain aspect ratio)
        let scaleFactor: CGFloat
        if totalTargetParticles > maxParticles {
            scaleFactor = sqrt(CGFloat(maxParticles) / CGFloat(totalTargetParticles))
        } else {
            scaleFactor = 1.0
        }
        
        let particlesPerRow = max(1, Int(CGFloat(targetParticlesPerRow) * scaleFactor))
        let particlesPerColumn = max(1, Int(CGFloat(targetParticlesPerColumn) * scaleFactor))
        
        // Calculate actual particle size to evenly divide the frame
        let actualParticleWidth = frame.width / CGFloat(particlesPerRow)
        let actualParticleHeight = frame.height / CGFloat(particlesPerColumn)
        
        // Create particles in a grid pattern
        for row in 0..<particlesPerColumn {
            for col in 0..<particlesPerRow {
                // Calculate source rect in image coordinates
                let sourceX = CGFloat(col) / CGFloat(particlesPerRow) * imageSize.width
                let sourceY = CGFloat(row) / CGFloat(particlesPerColumn) * imageSize.height
                let sourceWidth = imageSize.width / CGFloat(particlesPerRow)
                let sourceHeight = imageSize.height / CGFloat(particlesPerColumn)
                
                // Crop image to this particle's region
                guard let cgImage = image.cgImage,
                      let croppedCGImage = cgImage.cropping(to: CGRect(
                        x: max(0, sourceX),
                        y: max(0, sourceY),
                        width: min(sourceWidth, imageSize.width - sourceX),
                        height: min(sourceHeight, imageSize.height - sourceY)
                      )) else {
                    continue
                }
                
                let particleImage = UIImage(cgImage: croppedCGImage)
                
                // Create particle view
                let particleView = UIImageView(image: particleImage)
                particleView.contentMode = .scaleToFill
                particleView.clipsToBounds = true
                
                // Position particle in container coordinates
                let particleX = frame.minX + CGFloat(col) * actualParticleWidth
                let particleY = frame.minY + CGFloat(row) * actualParticleHeight
                particleView.frame = CGRect(
                    x: particleX,
                    y: particleY,
                    width: actualParticleWidth,
                    height: actualParticleHeight
                )
                
                particles.append(particleView)
            }
        }
        
        print("✅ [DeleteAnimator] Created \(particles.count) particles (grid: \(particlesPerRow)x\(particlesPerColumn))")
        return particles
    }
    
    /// Animate particles with directional movement, fade, and scale
    /// - Parameters:
    ///   - particles: Array of particle views to animate
    ///   - completion: Called when all animations complete
    private func animateParticles(_ particles: [UIView], completion: @escaping () -> Void) {
        guard let container = containerView else {
            print("⚠️ [DeleteAnimator] No container view for particles")
            completion()
            return
        }
        
        guard !particles.isEmpty else {
            print("⚠️ [DeleteAnimator] No particles to animate")
            completion()
            return
        }
        
        // Add all particles to container and ensure they're visible
        particles.forEach { particle in
            particle.alpha = 1.0 // Ensure particles start visible
            particle.isHidden = false
            particle.isOpaque = false
            particle.backgroundColor = .clear
            container.addSubview(particle)
        }
        
        // Bring all particles to front to ensure visibility above other content
        particles.forEach { container.bringSubviewToFront($0) }
        
        particleViews = particles
        
        if let firstParticle = particles.first {
            print("✅ [DeleteAnimator] Added \(particles.count) particles to container. First particle frame: \(firstParticle.frame), container bounds: \(container.bounds)")
        } else {
            print("⚠️ [DeleteAnimator] No particles to add!")
        }
        
        // Calculate animation parameters
        let screenWidth = UIScreen.main.bounds.width
        let baseDistance = screenWidth * 0.5 // Particles travel 50% of screen width
        let randomSpread: CGFloat = 100 // Random spread for natural look
        
        // Animate each particle with slight randomization for natural effect
        var completedAnimations = 0
        let totalAnimations = particles.count
        
        for (index, particle) in particles.enumerated() {
            // Randomize timing slightly (0-0.1s delay) for staggered effect
            let delay = Double(index % 10) * 0.01
            
            // Randomize distance and angle for natural particle spread
            let randomFactor = CGFloat.random(in: 0.7...1.3)
            let distance = baseDistance * randomFactor * directionalMultiplier
            let verticalOffset = CGFloat.random(in: -randomSpread...randomSpread)
            
            // Calculate final position
            let finalX = particle.center.x + distance
            let finalY = particle.center.y + verticalOffset
            
            // Animate particle
            UIView.animate(
                withDuration: animationDuration,
                delay: delay,
                options: [.curveEaseOut, .allowUserInteraction],
                animations: {
                    // Move particle directionally
                    particle.center = CGPoint(x: finalX, y: finalY)
                    
                    // Fade out
                    particle.alpha = 0
                    
                    // Scale down slightly (0.3x for subtle shrink)
                    particle.transform = CGAffineTransform(scaleX: 0.3, y: 0.3)
                },
                completion: { _ in
                    // Remove particle from view hierarchy
                    particle.removeFromSuperview()
                    
                    completedAnimations += 1
                    
                    // Call completion when all particles are done
                    if completedAnimations == totalAnimations {
                        // Clean up
                        self.particleViews.removeAll()
                        completion()
                    }
                }
            )
        }
    }
    
    // MARK: - Cleanup
    
    /// Cancel any ongoing animations and clean up
    func cancel() {
        particleViews.forEach { view in
            view.layer.removeAllAnimations()
            view.removeFromSuperview()
        }
        particleViews.removeAll()
    }
}
