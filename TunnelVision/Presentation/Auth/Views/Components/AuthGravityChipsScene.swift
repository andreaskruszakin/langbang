import SpriteKit
import UIKit
import CoreMotion

/// Chip data matching VisionSuggestion format (emoji + name)
struct ChipData: Equatable {
    let emoji: String
    let name: String
    
    var id: String { "\(emoji)\(name)" }
}

/// SpriteKit scene that displays falling "chip" capsules with physics
/// Design matches VisionSuggestionsBar chip styling exactly
final class AuthGravityChipsScene: SKScene {

    let chipData: [ChipData]
    private let groundHeightRatio: CGFloat
    private let spawnHeightRatio: CGFloat
    private let spawnTopInset: CGFloat
    private let baseGravity: CGFloat = 9.8
    private let minDownwardGravity: CGFloat = 0.35
    private let horizontalTiltStrength: CGFloat = 1.7
    private let gravitySmoothing: CGFloat = 0.24
    private var smoothedGravity = CGVector(dx: 0, dy: -9.8)
    private let boundaryNodeName = "authGravityBoundaries"
    private let chipNodeName = "authGravityChip"
    private var hasSpawnedChips = false
    
    /// Motion manager for accelerometer
    private let motionManager = CMMotionManager()
    
    /// Callback when a chip is selected
    var onChipSelected: ((ChipData) -> Void)?
    
    /// Currently selected chip ID
    private var selectedChipId: String?
    
    convenience init(
        chips: [(String, String)],
        groundHeightRatio: CGFloat = 0.12,
        spawnHeightRatio: CGFloat = 0.78,
        spawnTopInset: CGFloat = 36
    ) {
        let data = chips.map { ChipData(emoji: $0.0, name: $0.1) }
        self.init(
            chipData: data,
            groundHeightRatio: groundHeightRatio,
            spawnHeightRatio: spawnHeightRatio,
            spawnTopInset: spawnTopInset
        )
    }

    init(
        chipData: [ChipData],
        groundHeightRatio: CGFloat = 0.12,
        spawnHeightRatio: CGFloat = 0.78,
        spawnTopInset: CGFloat = 36
    ) {
        self.chipData = chipData
        self.groundHeightRatio = groundHeightRatio
        self.spawnHeightRatio = spawnHeightRatio
        self.spawnTopInset = spawnTopInset
        super.init(size: .zero)
        scaleMode = .resizeFill
        backgroundColor = .clear
    }

    required init?(coder: NSCoder) { fatalError() }
    
    deinit {
        motionManager.stopAccelerometerUpdates()
        motionManager.stopDeviceMotionUpdates()
        UIDevice.current.endGeneratingDeviceOrientationNotifications()
    }

    override func didMove(to view: SKView) {
        size = view.bounds.size
        view.allowsTransparency = true
        physicsWorld.gravity = CGVector(dx: 0, dy: -baseGravity)
        UIDevice.current.beginGeneratingDeviceOrientationNotifications()

        guard isValidSceneSize else {
            startAccelerometer()
            return
        }

        addOrRefreshBoundaries()
        respawnChips()
        startAccelerometer()
    }

    override func didChangeSize(_ oldSize: CGSize) {
        super.didChangeSize(oldSize)
        guard isValidSceneSize else { return }
        addOrRefreshBoundaries()

        // SpriteView previews can start with zero size then expand; repopulate once size is real.
        if !hasSpawnedChips || oldSize == .zero {
            respawnChips()
        }
    }
    
    // MARK: - Accelerometer
    
    private func startAccelerometer() {
        guard motionManager.isDeviceMotionAvailable else {
            physicsWorld.gravity = CGVector(dx: 0, dy: -baseGravity)
            return
        }

        // Device-motion gravity is more stable than raw accelerometer and better for tilt interactions.
        motionManager.deviceMotionUpdateInterval = 1.0 / 60.0
        motionManager.startDeviceMotionUpdates(to: .main) { [weak self] motion, _ in
            guard let self, let motion else { return }

            let mapped = self.mappedGravity(from: motion.gravity, orientation: UIDevice.current.orientation)
            let targetDx = mapped.dx * self.baseGravity * self.horizontalTiltStrength
            let targetDy = min(-self.minDownwardGravity, mapped.dy * self.baseGravity)

            self.smoothedGravity.dx += (targetDx - self.smoothedGravity.dx) * self.gravitySmoothing
            self.smoothedGravity.dy += (targetDy - self.smoothedGravity.dy) * self.gravitySmoothing

            self.physicsWorld.gravity = self.smoothedGravity
        }
    }

    private func mappedGravity(from gravity: CMAcceleration, orientation: UIDeviceOrientation) -> CGVector {
        // Map CoreMotion gravity into SpriteKit scene coordinates by current device orientation.
        switch orientation {
        case .portrait:
            return CGVector(dx: gravity.x, dy: gravity.y)
        case .portraitUpsideDown:
            return CGVector(dx: -gravity.x, dy: -gravity.y)
        case .landscapeLeft:
            return CGVector(dx: -gravity.y, dy: gravity.x)
        case .landscapeRight:
            return CGVector(dx: gravity.y, dy: -gravity.x)
        default:
            // Fallback keeps motion responsive even when orientation is unknown/flat.
            return CGVector(dx: gravity.x, dy: gravity.y)
        }
    }
    
    // MARK: - Touch Handling
    
    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let touch = touches.first else { return }
        let location = touch.location(in: self)
        
        // Find the chip node at this location
        let nodesAtPoint = nodes(at: location)
        for node in nodesAtPoint {
            if let shapeNode = node as? SKShapeNode,
               let chipId = shapeNode.userData?["chipId"] as? String,
               let chip = chipData.first(where: { $0.id == chipId }) {
                selectChip(chipId: chipId, node: shapeNode)
                onChipSelected?(chip)
                break
            }
        }
    }
    
    private func selectChip(chipId: String, node: SKShapeNode) {
        // Deselect previous chip
        if let previousId = selectedChipId {
            deselectChip(withId: previousId)
        }
        
        // Select new chip
        selectedChipId = chipId
        
        // Visual feedback - brighter border and fill
        node.strokeColor = UIColor.white.withAlphaComponent(0.8)
        node.lineWidth = 2
        node.fillColor = UIColor.white.withAlphaComponent(0.2)
        
        // Scale animation
        let scaleUp = SKAction.scale(to: 1.1, duration: 0.1)
        let scaleDown = SKAction.scale(to: 1.0, duration: 0.1)
        scaleUp.timingMode = .easeOut
        scaleDown.timingMode = .easeOut
        node.run(.sequence([scaleUp, scaleDown]))
    }
    
    private func deselectChip(withId chipId: String) {
        // Find the chip node and reset its appearance
        for child in children {
            if let shapeNode = child as? SKShapeNode,
               shapeNode.userData?["chipId"] as? String == chipId {
                shapeNode.strokeColor = UIColor.white.withAlphaComponent(0.15)
                shapeNode.lineWidth = 1
                shapeNode.fillColor = UIColor.white.withAlphaComponent(0.1)
                break
            }
        }
    }
    
    /// Update selection from external source
    func updateSelection(chipId: String?) {
        if let previousId = selectedChipId {
            deselectChip(withId: previousId)
        }
        
        selectedChipId = chipId
        
        if let chipId = chipId {
            for child in children {
                if let shapeNode = child as? SKShapeNode,
                   shapeNode.userData?["chipId"] as? String == chipId {
                    shapeNode.strokeColor = UIColor.white.withAlphaComponent(0.8)
                    shapeNode.lineWidth = 2
                    shapeNode.fillColor = UIColor.white.withAlphaComponent(0.2)
                    break
                }
            }
        }
    }
    
    // MARK: - Setup
    
    private func addOrRefreshBoundaries() {
        childNode(withName: boundaryNodeName)?.removeFromParent()

        let container = SKNode()
        container.name = boundaryNodeName

        let ground = SKNode()
        ground.position = CGPoint(x: size.width / 2, y: size.height * groundHeightRatio)
        ground.physicsBody = SKPhysicsBody(rectangleOf: CGSize(width: size.width * 2, height: 40))
        ground.physicsBody?.isDynamic = false
        ground.physicsBody?.friction = 1.0
        container.addChild(ground)

        let ceiling = SKNode()
        ceiling.position = CGPoint(x: size.width / 2, y: size.height + 20)
        ceiling.physicsBody = SKPhysicsBody(rectangleOf: CGSize(width: size.width * 2, height: 40))
        ceiling.physicsBody?.isDynamic = false
        container.addChild(ceiling)
        
        let leftWall = SKNode()
        leftWall.position = CGPoint(x: -10, y: size.height / 2)
        leftWall.physicsBody = SKPhysicsBody(rectangleOf: CGSize(width: 20, height: size.height * 2))
        leftWall.physicsBody?.isDynamic = false
        container.addChild(leftWall)
        
        let rightWall = SKNode()
        rightWall.position = CGPoint(x: size.width + 10, y: size.height / 2)
        rightWall.physicsBody = SKPhysicsBody(rectangleOf: CGSize(width: 20, height: size.height * 2))
        rightWall.physicsBody?.isDynamic = false
        container.addChild(rightWall)

        addChild(container)
    }

    private func respawnChips() {
        removeExistingChips()
        spawnChips()
    }

    private func removeExistingChips() {
        enumerateChildNodes(withName: chipNodeName) { node, _ in
            node.removeFromParent()
        }
        hasSpawnedChips = false
    }

    private func spawnChips() {
        guard isValidSceneSize else { return }

        // Keep spawn positions inside the ceiling boundary so chips are always visible, including previews.
        let minX: CGFloat = 60
        let maxX: CGFloat = max(minX + 1, size.width - 60)
        let baseY = size.height * spawnHeightRatio
        let stepY: CGFloat = 30
        let maxSpawnY = size.height - spawnTopInset

        for (index, chip) in chipData.enumerated() {
            let node = makeChipNode(chip: chip)

            let x = CGFloat.random(in: minX...maxX)
            let y = min(baseY + CGFloat(index) * stepY, maxSpawnY)
            
            node.position = CGPoint(x: x, y: y)
            node.zRotation = CGFloat.random(in: -.pi/5 ... .pi/5)
            node.setScale(1.0)
            node.name = chipNodeName
            
            if let sizeValue = node.userData?["capsuleSize"] as? NSValue {
                node.physicsBody = makeBody(size: sizeValue.cgSizeValue)
            }
            
            addChild(node)
        }
        hasSpawnedChips = true
    }

    private var isValidSceneSize: Bool {
        size.width > 1 && size.height > 1
    }

    // MARK: - Physics

    private func makeBody(size: CGSize) -> SKPhysicsBody {
        let body = SKPhysicsBody(rectangleOf: size, center: CGPoint.zero)
        body.restitution = 0.15
        body.angularDamping = 1.4
        body.friction = 0.55
        body.linearDamping = 0.35
        body.allowsRotation = true
        return body
    }

    // MARK: - Chip Creation

    private func makeChipNode(chip: ChipData) -> SKShapeNode {
        let font = UIFont.systemFont(ofSize: 17, weight: .medium)
        let text = "\(chip.emoji) \(chip.name)"
        let textSize = (text as NSString).size(withAttributes: [.font: font])
        
        let horizontalPadding: CGFloat = 32
        let verticalPadding: CGFloat = 24
        let capsuleSize = CGSize(
            width: ceil(textSize.width + horizontalPadding),
            height: ceil(textSize.height + verticalPadding)
        )

        let shape = SKShapeNode(rectOf: capsuleSize, cornerRadius: capsuleSize.height / 2)
        shape.fillColor = UIColor.white.withAlphaComponent(0.1)
        shape.strokeColor = UIColor.white.withAlphaComponent(0.15)
        shape.lineWidth = 1
        shape.isUserInteractionEnabled = false
        
        // Store chip ID and size
        shape.userData = [
            "capsuleSize": NSValue(cgSize: capsuleSize),
            "chipId": chip.id
        ]

        let label = UILabel()
        label.backgroundColor = .clear
        label.text = text
        label.font = font
        label.textColor = UIColor.white.withAlphaComponent(0.9)
        label.sizeToFit()

        let renderer = UIGraphicsImageRenderer(size: label.bounds.size)
        let labelImage = renderer.image { context in
            label.layer.render(in: context.cgContext)
        }
        
        let texture = SKTexture(image: labelImage)
        let sprite = SKSpriteNode(texture: texture)
        sprite.position = CGPoint.zero
        sprite.zPosition = 1
        shape.addChild(sprite)

        return shape
    }
}
