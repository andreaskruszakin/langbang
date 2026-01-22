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
    private let baseGravity: CGFloat = 9.8
    private let bounce: CGFloat = 0.25
    
    /// Motion manager for accelerometer
    private let motionManager = CMMotionManager()
    
    /// Callback when a chip is selected
    var onChipSelected: ((ChipData) -> Void)?
    
    /// Currently selected chip ID
    private var selectedChipId: String?
    
    convenience init(chips: [(String, String)]) {
        let data = chips.map { ChipData(emoji: $0.0, name: $0.1) }
        self.init(chipData: data)
    }

    init(chipData: [ChipData]) {
        self.chipData = chipData
        super.init(size: CGSize(width: UIScreen.main.bounds.width, height: UIScreen.main.bounds.height))
        scaleMode = .resizeFill
        backgroundColor = .clear
    }

    required init?(coder: NSCoder) { fatalError() }
    
    deinit {
        motionManager.stopAccelerometerUpdates()
    }

    override func didMove(to view: SKView) {
        view.allowsTransparency = true
        physicsWorld.gravity = CGVector(dx: 0, dy: -baseGravity)
        
        addBoundaries()
        spawnChips()
        startAccelerometer()
    }
    
    // MARK: - Accelerometer
    
    private func startAccelerometer() {
        guard motionManager.isAccelerometerAvailable else { return }
        
        motionManager.accelerometerUpdateInterval = 1.0 / 60.0
        motionManager.startAccelerometerUpdates(to: .main) { [weak self] data, error in
            guard let self = self, let data = data else { return }
            
            // Map accelerometer data to gravity
            // x: left/right tilt, y: forward/back tilt
            let gravityX = CGFloat(data.acceleration.x) * self.baseGravity
            let gravityY = CGFloat(data.acceleration.y) * self.baseGravity
            
            self.physicsWorld.gravity = CGVector(dx: gravityX, dy: gravityY)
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
    
    private func addBoundaries() {
        let ground = SKNode()
        ground.position = CGPoint(x: size.width / 2, y: size.height * 0.12)
        ground.physicsBody = SKPhysicsBody(rectangleOf: CGSize(width: size.width * 2, height: 40))
        ground.physicsBody?.isDynamic = false
        ground.physicsBody?.friction = 1.0
        addChild(ground)
        
        let leftWall = SKNode()
        leftWall.position = CGPoint(x: -10, y: size.height / 2)
        leftWall.physicsBody = SKPhysicsBody(rectangleOf: CGSize(width: 20, height: size.height * 2))
        leftWall.physicsBody?.isDynamic = false
        addChild(leftWall)
        
        let rightWall = SKNode()
        rightWall.position = CGPoint(x: size.width + 10, y: size.height / 2)
        rightWall.physicsBody = SKPhysicsBody(rectangleOf: CGSize(width: 20, height: size.height * 2))
        rightWall.physicsBody?.isDynamic = false
        addChild(rightWall)
    }

    private func spawnChips() {
        for (index, chip) in chipData.enumerated() {
            let node = makeChipNode(chip: chip)

            let x = CGFloat.random(in: 60...(size.width - 60))
            let y = size.height + 80 + CGFloat(index * 35)
            
            node.position = CGPoint(x: x, y: y)
            node.zRotation = CGFloat.random(in: -.pi/5 ... .pi/5)
            node.setScale(1.0)
            
            if let sizeValue = node.userData?["capsuleSize"] as? NSValue {
                node.physicsBody = makeBody(size: sizeValue.cgSizeValue)
            }
            
            addChild(node)
        }
    }

    // MARK: - Physics

    private func makeBody(size: CGSize) -> SKPhysicsBody {
        let body = SKPhysicsBody(rectangleOf: size, center: CGPoint.zero)
        body.restitution = 0.1
        body.angularDamping = 2.0
        body.friction = 0.9
        body.linearDamping = 0.5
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
