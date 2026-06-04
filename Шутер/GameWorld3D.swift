//
//  GameWorld3D.swift
//  Шутер
//

import AudioToolbox
import QuartzCore
import UIKit
import SceneKit
import simd

enum MatchEndState: Equatable {
    case none
    case victory
    case defeat
}

final class GameWorld3D: NSObject {

    let scene: SCNScene

    var moveInput = SIMD2<Float>(0, 0)
    var lookDeltaYaw: Float = 0

    private let playerRoot = SCNNode()
    private let cameraRig = SCNNode()
    private let cameraNode = SCNNode()
    private var groundContainer = SCNNode()
    private var targetNodes: [SCNNode] = []

    private var cameraYaw: Float = 0
    private var lastShotTime: TimeInterval = 0

    private(set) var score = 0
    private(set) var isPaused = true
    private(set) var matchEndState: MatchEndState = .none

    private var playerHealth: Float = 100
    private let maxPlayerHealth: Float = 100
    private var ammoInMagazine = 30
    private var reserveAmmoCount = 60
    private let magazineCapacity = 30
    private var reloadCompletionTime: TimeInterval = 0
    private var pendingReload = false

    private var botNextFireAt: [TimeInterval] = []
    private var muzzleFlashEndTime: TimeInterval = 0
    private var muzzleFlashNode: SCNNode?

    private let botMoveSpeed: Float = 3.4
    private let botFireCooldown: TimeInterval = 1.12
    private let botDamage: Float = 9
    private let reloadDuration: TimeInterval = 1.32

    var remainingTargets: Int { targetNodes.filter { $0.parent != nil }.count }

    var isReloadingWeapon: Bool { pendingReload && CACurrentMediaTime() < reloadCompletionTime }

    var playerHealthFraction: Float { max(0, min(1, playerHealth / maxPlayerHealth)) }

    var ammoDisplayString: String { "\(ammoInMagazine) / \(reserveAmmoCount)" }

    var matchStatusText: String {
        if isPaused {
            switch matchEndState {
            case .victory: return "Победа"
            case .defeat: return "Поражение"
            case .none: return "Матч на паузе"
            }
        }
        if remainingTargets == 0 {
            return "Площадка зачищена"
        }
        return "В бою: \(remainingTargets) противников"
    }

    private let arenaSize: Float = 72
    private let playerSpeed: Float = 7.3
    private let cameraDistance: Float = 7.8
    private let cameraHeight: Float = 3.6
    private let fireCooldown: TimeInterval = 0.14

    override init() {
        scene = SCNScene()
        super.init()
        buildWorld()
    }

    func startMatch() {
        resetMatch()
        isPaused = false
    }

    func resetMatch() {
        score = 0
        matchEndState = .none
        playerHealth = maxPlayerHealth
        ammoInMagazine = magazineCapacity
        reserveAmmoCount = 60
        pendingReload = false
        reloadCompletionTime = 0
        lastShotTime = 0
        moveInput = .zero
        lookDeltaYaw = 0
        cameraYaw = 0
        playerRoot.position = SCNVector3(0, 0, 20)
        playerRoot.eulerAngles = SCNVector3Zero
        respawnTargets()
        updateCamera()
    }

    func setPaused(_ paused: Bool) {
        isPaused = paused
    }

    /// Ручная перезарядка (кнопка в UI).
    func tryReload(atTime time: TimeInterval) {
        guard !isPaused else { return }
        guard !pendingReload else { return }
        guard ammoInMagazine < magazineCapacity, reserveAmmoCount > 0 else { return }
        pendingReload = true
        reloadCompletionTime = time + reloadDuration
    }

    private func buildWorld() {
        scene.rootNode.childNodes.forEach { $0.removeFromParentNode() }
        scene.background.contents = makeSkyGradient()
        configureAtmosphere()
        scene.physicsWorld.gravity = SCNVector3(0, -18, 0)

        addLights()
        addEnvironment()
        buildPlayer()
        buildCamera()
        resetMatch()
    }

    private func makeSkyGradient() -> UIImage {
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: 8, height: 256))
        return renderer.image { context in
            let colors = [
                UIColor(red: 0.87, green: 0.77, blue: 0.58, alpha: 1).cgColor,
                UIColor(red: 0.39, green: 0.58, blue: 0.69, alpha: 1).cgColor,
                UIColor(red: 0.10, green: 0.18, blue: 0.24, alpha: 1).cgColor
            ] as CFArray
            let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 0.45, 1])!
            context.cgContext.drawLinearGradient(
                gradient,
                start: CGPoint(x: 4, y: 0),
                end: CGPoint(x: 4, y: 256),
                options: []
            )
        }
    }

    private func configureAtmosphere() {
        scene.fogStartDistance = 38
        scene.fogEndDistance = 108
        scene.fogColor = UIColor(red: 0.50, green: 0.58, blue: 0.62, alpha: 1)
    }

    private func addLights() {
        let ambient = SCNNode()
        ambient.light = SCNLight()
        ambient.light?.type = .ambient
        ambient.light?.color = UIColor(white: 0.52, alpha: 1)
        scene.rootNode.addChildNode(ambient)

        let sun = SCNNode()
        sun.light = SCNLight()
        sun.light?.type = .directional
        sun.light?.castsShadow = true
        sun.light?.shadowColor = UIColor(white: 0, alpha: 0.25)
        sun.light?.shadowSampleCount = 16
        sun.light?.shadowRadius = 4
        sun.eulerAngles = SCNVector3(-0.95, 0.52, 0.05)
        scene.rootNode.addChildNode(sun)

        let fill = SCNNode()
        fill.light = SCNLight()
        fill.light?.type = .omni
        fill.light?.color = UIColor(red: 0.92, green: 0.72, blue: 0.52, alpha: 0.35)
        fill.position = SCNVector3(-10, 12, 14)
        scene.rootNode.addChildNode(fill)
    }

    private func addEnvironment() {
        groundContainer.removeFromParentNode()
        groundContainer = SCNNode()
        scene.rootNode.addChildNode(groundContainer)

        let ground = SCNFloor()
        ground.reflectivity = 0
        ground.firstMaterial = MaterialFactory.pbr(
            diffuse: UIColor(red: 0.26, green: 0.29, blue: 0.23, alpha: 1),
            roughness: 0.98,
            metalness: 0.02
        )
        let groundNode = SCNNode(geometry: ground)
        groundNode.name = "ground"
        groundNode.physicsBody = SCNPhysicsBody(type: .static, shape: nil)
        groundContainer.addChildNode(groundNode)

        let half = arenaSize * 0.5
        let perimeterSpecs: [(SCNVector3, CGFloat, CGFloat)] = [
            (SCNVector3(0, 1.8, -half), CGFloat(arenaSize), 1.6),
            (SCNVector3(0, 1.8, half), CGFloat(arenaSize), 1.6),
            (SCNVector3(-half, 1.8, 0), 1.6, CGFloat(arenaSize)),
            (SCNVector3(half, 1.8, 0), 1.6, CGFloat(arenaSize))
        ]

        for spec in perimeterSpecs {
            let wall = SCNBox(width: spec.1, height: 3.6, length: spec.2, chamferRadius: 0.08)
            wall.firstMaterial = MaterialFactory.pbr(
                diffuse: UIColor(red: 0.22, green: 0.24, blue: 0.28, alpha: 1),
                roughness: 0.88,
                metalness: 0.04
            )
            let node = SCNNode(geometry: wall)
            node.position = spec.0
            node.name = "cover"
            node.castsShadow = true
            groundContainer.addChildNode(node)
        }

        addRoadSection()
        addCompounds()
        addCoverProps()
        WorldLayout.addGentleHill(to: groundContainer)
        WorldLayout.addArenaExtras(to: groundContainer, arenaHalfExtent: arenaSize * 0.5, seed: 0x4D52_4147)
        WorldLayout.addDistantSilhouettes(to: scene.rootNode, arenaHalfExtent: arenaSize * 0.5)
    }

    private func addRoadSection() {
        let asphalt = SCNBox(width: 18, height: 0.04, length: CGFloat(arenaSize - 8), chamferRadius: 0)
        asphalt.firstMaterial = MaterialFactory.pbr(
            diffuse: UIColor(red: 0.18, green: 0.19, blue: 0.20, alpha: 1),
            roughness: 0.92,
            metalness: 0.0
        )
        let road = SCNNode(geometry: asphalt)
        road.position = SCNVector3(0, 0.02, 0)
        road.name = "ground"
        groundContainer.addChildNode(road)

        for z in stride(from: -28, through: 28, by: 8) {
            let stripe = SCNBox(width: 0.5, height: 0.05, length: 3.2, chamferRadius: 0)
            stripe.firstMaterial = MaterialFactory.pbr(
                diffuse: UIColor(red: 0.88, green: 0.85, blue: 0.68, alpha: 1),
                roughness: 0.72,
                metalness: 0.0
            )
            let stripeNode = SCNNode(geometry: stripe)
            stripeNode.position = SCNVector3(0, 0.05, Float(z))
            stripeNode.name = "ground"
            groundContainer.addChildNode(stripeNode)
        }
    }

    private func addCompounds() {
        let compounds: [(SIMD3<Float>, SIMD3<Float>, UIColor)] = [
            (SIMD3(-18, 2.2, -18), SIMD3(10, 4.4, 8), UIColor(red: 0.63, green: 0.50, blue: 0.37, alpha: 1)),
            (SIMD3(20, 2.0, -10), SIMD3(8, 4.0, 10), UIColor(red: 0.44, green: 0.50, blue: 0.55, alpha: 1)),
            (SIMD3(-20, 1.8, 18), SIMD3(7, 3.6, 7), UIColor(red: 0.56, green: 0.44, blue: 0.33, alpha: 1))
        ]

        for compound in compounds {
            let building = SCNBox(
                width: CGFloat(compound.1.x),
                height: CGFloat(compound.1.y),
                length: CGFloat(compound.1.z),
                chamferRadius: 0.12
            )
            building.firstMaterial = MaterialFactory.pbr(diffuse: compound.2, roughness: 0.9, metalness: 0.06)
            let node = SCNNode(geometry: building)
            node.position = SCNVector3(compound.0.x, compound.0.y, compound.0.z)
            node.name = "cover"
            node.castsShadow = true
            groundContainer.addChildNode(node)

            let roof = SCNPyramid(width: CGFloat(compound.1.x + 0.6), height: 1.2, length: CGFloat(compound.1.z + 0.6))
            roof.firstMaterial = MaterialFactory.pbr(
                diffuse: UIColor(red: 0.28, green: 0.16, blue: 0.12, alpha: 1),
                roughness: 0.82,
                metalness: 0.0
            )
            let roofNode = SCNNode(geometry: roof)
            roofNode.position = SCNVector3(compound.0.x, compound.0.y + compound.1.y * 0.5 + 0.6, compound.0.z)
            roofNode.eulerAngles.y = .pi / 4
            roofNode.name = "cover"
            roofNode.castsShadow = true
            groundContainer.addChildNode(roofNode)
        }
    }

    private func addCoverProps() {
        let props: [(SIMD3<Float>, SIMD3<Float>, UIColor)] = [
            (SIMD3(-6, 0.8, -8), SIMD3(2.0, 1.6, 2.0), UIColor(red: 0.45, green: 0.31, blue: 0.18, alpha: 1)),
            (SIMD3(7, 0.8, -4), SIMD3(2.4, 1.6, 2.4), UIColor(red: 0.22, green: 0.42, blue: 0.53, alpha: 1)),
            (SIMD3(9, 1.0, 15), SIMD3(6.0, 2.0, 2.0), UIColor(red: 0.61, green: 0.27, blue: 0.22, alpha: 1)),
            (SIMD3(-9, 1.0, 10), SIMD3(5.0, 2.0, 2.2), UIColor(red: 0.35, green: 0.44, blue: 0.38, alpha: 1)),
            (SIMD3(18, 0.7, 9), SIMD3(2.0, 1.4, 2.0), UIColor(red: 0.41, green: 0.35, blue: 0.25, alpha: 1)),
            (SIMD3(-16, 0.7, 4), SIMD3(2.0, 1.4, 2.0), UIColor(red: 0.23, green: 0.33, blue: 0.46, alpha: 1))
        ]

        for prop in props {
            let geo = SCNBox(
                width: CGFloat(prop.1.x),
                height: CGFloat(prop.1.y),
                length: CGFloat(prop.1.z),
                chamferRadius: 0.08
            )
            geo.firstMaterial = MaterialFactory.pbr(diffuse: prop.2, roughness: 0.92, metalness: 0.04)
            let node = SCNNode(geometry: geo)
            node.position = SCNVector3(prop.0.x, prop.0.y, prop.0.z)
            node.name = "cover"
            node.castsShadow = true
            groundContainer.addChildNode(node)
        }
    }

    private func buildPlayer() {
        playerRoot.removeFromParentNode()
        playerRoot.name = "player"
        playerRoot.position = SCNVector3(0, 0, 20)
        playerRoot.addChildNode(
            makeHumanoid(
                bodyColor: UIColor(red: 0.16, green: 0.47, blue: 0.78, alpha: 1),
                accentColor: UIColor(red: 0.96, green: 0.69, blue: 0.23, alpha: 1),
                skinColor: UIColor(red: 0.95, green: 0.82, blue: 0.72, alpha: 1),
                name: "player"
            )
        )
        scene.rootNode.addChildNode(playerRoot)
    }

    private func makeHumanoid(bodyColor: UIColor, accentColor: UIColor, skinColor: UIColor, name: String) -> SCNNode {
        let root = SCNNode()
        root.name = name

        let torso = SCNCapsule(capRadius: 0.23, height: 0.98)
        torso.firstMaterial = MaterialFactory.pbr(diffuse: bodyColor, roughness: 0.7, metalness: 0.08)
        let torsoNode = SCNNode(geometry: torso)
        torsoNode.position = SCNVector3(0, 1.18, 0)
        torsoNode.name = name
        torsoNode.castsShadow = true
        root.addChildNode(torsoNode)

        let pocketL = SCNBox(width: 0.14, height: 0.18, length: 0.06, chamferRadius: 0.02)
        pocketL.firstMaterial = MaterialFactory.pbr(diffuse: accentColor, roughness: 0.62, metalness: 0.04)
        let pocketLNode = SCNNode(geometry: pocketL)
        pocketLNode.position = SCNVector3(-0.22, 1.0, 0.16)
        pocketLNode.name = name
        root.addChildNode(pocketLNode)

        let pocketR = SCNBox(width: 0.14, height: 0.18, length: 0.06, chamferRadius: 0.02)
        pocketR.firstMaterial = MaterialFactory.pbr(diffuse: accentColor, roughness: 0.62, metalness: 0.04)
        let pocketRNode = SCNNode(geometry: pocketR)
        pocketRNode.position = SCNVector3(0.22, 1.0, 0.16)
        pocketRNode.name = name
        root.addChildNode(pocketRNode)

        let vest = SCNBox(width: 0.68, height: 0.68, length: 0.34, chamferRadius: 0.05)
        vest.firstMaterial = MaterialFactory.pbr(diffuse: accentColor, roughness: 0.55, metalness: 0.05)
        let vestNode = SCNNode(geometry: vest)
        vestNode.position = SCNVector3(0, 1.18, 0.02)
        vestNode.name = name
        vestNode.castsShadow = true
        root.addChildNode(vestNode)

        let head = SCNSphere(radius: 0.24)
        head.firstMaterial = MaterialFactory.pbr(diffuse: skinColor, roughness: 0.9, metalness: 0.0)
        let headNode = SCNNode(geometry: head)
        headNode.position = SCNVector3(0, 1.92, 0)
        headNode.name = name
        headNode.castsShadow = true
        root.addChildNode(headNode)

        let helmet = SCNSphere(radius: 0.26)
        helmet.firstMaterial = MaterialFactory.pbr(
            diffuse: UIColor(red: 0.14, green: 0.16, blue: 0.18, alpha: 1),
            roughness: 0.48,
            metalness: 0.38
        )
        let helmetNode = SCNNode(geometry: helmet)
        helmetNode.position = SCNVector3(0, 1.99, 0)
        helmetNode.scale = SCNVector3(1, 0.8, 1)
        helmetNode.name = name
        helmetNode.castsShadow = true
        root.addChildNode(helmetNode)

        let backpack = SCNBox(width: 0.42, height: 0.58, length: 0.18, chamferRadius: 0.03)
        backpack.firstMaterial = MaterialFactory.pbr(
            diffuse: UIColor(red: 0.16, green: 0.19, blue: 0.21, alpha: 1),
            roughness: 0.85,
            metalness: 0.06
        )
        let backpackNode = SCNNode(geometry: backpack)
        backpackNode.position = SCNVector3(0, 1.12, 0.28)
        backpackNode.name = name
        backpackNode.castsShadow = true
        root.addChildNode(backpackNode)

        root.addChildNode(makeLimb(radius: 0.08, height: 0.76, color: skinColor, position: SCNVector3(-0.42, 1.12, 0), xTilt: 0.15, name: name, roughness: 0.88, metalness: 0.0))
        root.addChildNode(makeLimb(radius: 0.08, height: 0.76, color: skinColor, position: SCNVector3(0.42, 1.12, 0), xTilt: -0.15, name: name, roughness: 0.88, metalness: 0.0))

        let kneePadL = SCNBox(width: 0.22, height: 0.14, length: 0.22, chamferRadius: 0.03)
        kneePadL.firstMaterial = MaterialFactory.pbr(diffuse: UIColor(red: 0.18, green: 0.2, blue: 0.24, alpha: 1), roughness: 0.78, metalness: 0.12)
        let kneePadLNode = SCNNode(geometry: kneePadL)
        kneePadLNode.position = SCNVector3(-0.16, 0.52, 0.02)
        kneePadLNode.name = name
        root.addChildNode(kneePadLNode)

        let kneePadR = SCNBox(width: 0.22, height: 0.14, length: 0.22, chamferRadius: 0.03)
        kneePadR.firstMaterial = MaterialFactory.pbr(diffuse: UIColor(red: 0.18, green: 0.2, blue: 0.24, alpha: 1), roughness: 0.78, metalness: 0.12)
        let kneePadRNode = SCNNode(geometry: kneePadR)
        kneePadRNode.position = SCNVector3(0.16, 0.52, 0.02)
        kneePadRNode.name = name
        root.addChildNode(kneePadRNode)

        root.addChildNode(makeLimb(radius: 0.1, height: 1.02, color: UIColor(red: 0.21, green: 0.22, blue: 0.27, alpha: 1), position: SCNVector3(-0.16, 0.48, 0), xTilt: 0, name: name, roughness: 0.82, metalness: 0.06))
        root.addChildNode(makeLimb(radius: 0.1, height: 1.02, color: UIColor(red: 0.21, green: 0.22, blue: 0.27, alpha: 1), position: SCNVector3(0.16, 0.48, 0), xTilt: 0, name: name, roughness: 0.82, metalness: 0.06))

        let weapon = SCNNode()
        weapon.name = "weapon"

        let rifle = SCNBox(width: 0.12, height: 0.12, length: 1.18, chamferRadius: 0.03)
        rifle.firstMaterial = MaterialFactory.pbr(
            diffuse: UIColor(red: 0.11, green: 0.12, blue: 0.14, alpha: 1),
            roughness: 0.38,
            metalness: 0.82
        )
        let rifleNode = SCNNode(geometry: rifle)
        rifleNode.position = SCNVector3(0, 0, 0)
        rifleNode.castsShadow = true
        weapon.addChildNode(rifleNode)

        weapon.position = SCNVector3(0.42, 1.12, -0.38)
        weapon.eulerAngles.x = -.pi / 14
        root.addChildNode(weapon)

        return root
    }

    private func makeLimb(radius: CGFloat, height: CGFloat, color: UIColor, position: SCNVector3, xTilt: CGFloat, name: String, roughness: CGFloat, metalness: CGFloat = 0) -> SCNNode {
        let geometry = SCNCapsule(capRadius: radius, height: height)
        geometry.firstMaterial = MaterialFactory.pbr(diffuse: color, roughness: roughness, metalness: metalness)
        let node = SCNNode(geometry: geometry)
        node.position = position
        node.eulerAngles.z = Float(xTilt)
        node.name = name
        node.castsShadow = true
        return node
    }

    private func buildCamera() {
        cameraRig.removeFromParentNode()
        cameraRig.addChildNode(cameraNode)
        cameraNode.camera = SCNCamera()
        cameraNode.camera?.zFar = 240
        cameraNode.camera?.fieldOfView = 54
        cameraNode.camera?.wantsHDR = true
        cameraNode.camera?.exposureOffset = 0.12
        cameraNode.camera?.minimumExposure = -1.0
        cameraNode.camera?.maximumExposure = 2.2
        // Bloom post-effect is unavailable on iOS SCNCamera (macOS-only API).
        scene.rootNode.addChildNode(cameraRig)
    }

    private func respawnTargets() {
        targetNodes.forEach { $0.removeFromParentNode() }
        targetNodes.removeAll()

        let spawnPoints: [SIMD2<Float>] = [
            SIMD2(-24, -18), SIMD2(-11, -22), SIMD2(12, -20), SIMD2(24, -8),
            SIMD2(20, 10), SIMD2(12, 20), SIMD2(-8, 24), SIMD2(-24, 16),
            SIMD2(-20, 0), SIMD2(6, 4), SIMD2(18, -2), SIMD2(-4, -8)
        ]

        let t = CACurrentMediaTime()
        for index in 0..<spawnPoints.count {
            let colors: [(UIColor, UIColor)] = [
                (UIColor(red: 0.57, green: 0.28, blue: 0.22, alpha: 1), UIColor(red: 0.76, green: 0.65, blue: 0.21, alpha: 1)),
                (UIColor(red: 0.28, green: 0.42, blue: 0.32, alpha: 1), UIColor(red: 0.84, green: 0.38, blue: 0.18, alpha: 1)),
                (UIColor(red: 0.34, green: 0.35, blue: 0.52, alpha: 1), UIColor(red: 0.70, green: 0.68, blue: 0.64, alpha: 1))
            ]
            let pair = colors[index % colors.count]
            let targetRoot = SCNNode()
            targetRoot.name = "targetRoot"
            targetRoot.position = SCNVector3(spawnPoints[index].x, 0, spawnPoints[index].y)
            targetRoot.eulerAngles.y = Float.random(in: -.pi ... .pi)
            let humanoid = makeHumanoid(
                bodyColor: pair.0,
                accentColor: pair.1,
                skinColor: UIColor(red: 0.90, green: 0.75, blue: 0.63, alpha: 1),
                name: "target"
            )
            targetRoot.addChildNode(humanoid)
            targetRoot.castsShadow = true
            scene.rootNode.addChildNode(targetRoot)
            targetNodes.append(targetRoot)
        }

        botNextFireAt = (0..<targetNodes.count).map { i in
            t + Double(i) * 0.11 + 0.55
        }
    }

    private func updateCamera() {
        let playerPosition = playerRoot.presentation.worldPosition
        let focus = SCNVector3(playerPosition.x, playerPosition.y + 1.25, playerPosition.z)
        let camX = playerPosition.x + sin(cameraYaw) * cameraDistance
        let camZ = playerPosition.z + cos(cameraYaw) * cameraDistance
        cameraRig.position = SCNVector3(camX, cameraHeight, camZ)
        cameraNode.position = SCNVector3Zero
        cameraRig.look(at: focus)
    }

    func update(atTime time: TimeInterval, deltaTime dt: Float) {
        guard !isPaused else { return }

        applyReloadIfReady(at: time)

        if time >= muzzleFlashEndTime {
            muzzleFlashNode?.removeFromParentNode()
            muzzleFlashNode = nil
        }

        cameraYaw += lookDeltaYaw
        lookDeltaYaw = 0

        let sinY = sin(cameraYaw)
        let cosY = cos(cameraYaw)
        let forward = SIMD3<Float>(-sinY, 0, -cosY)
        let right = SIMD3<Float>(cosY, 0, -sinY)

        var move = right * moveInput.x + forward * moveInput.y
        let moveLength = simd_length(move)
        if moveLength > 0.001 {
            move /= moveLength
        } else {
            move = .zero
        }

        let current = playerRoot.position
        let nextX = current.x + move.x * playerSpeed * dt
        let nextZ = current.z + move.z * playerSpeed * dt
        let limit = arenaSize * 0.44

        playerRoot.position = SCNVector3(
            max(-limit, min(limit, nextX)),
            0,
            max(-limit, min(limit, nextZ))
        )

        if moveLength > 0.01 {
            playerRoot.eulerAngles.y = atan2(move.x, move.z)
        }

        updateBots(time: time, deltaTime: dt)
        updateCamera()
    }

    private func updateBots(time: TimeInterval, deltaTime dt: Float) {
        guard matchEndState == .none else { return }
        let playerPos = playerRoot.presentation.worldPosition
        let limit = arenaSize * 0.44

        for (index, root) in targetNodes.enumerated() {
            guard root.parent != nil else { continue }
            guard index < botNextFireAt.count else { continue }

            let pos = root.position
            var to = SIMD3<Float>(playerPos.x - pos.x, 0, playerPos.z - pos.z)
            let len = simd_length(to)
            if len > 0.15 {
                to /= len
                var nx = pos.x + to.x * botMoveSpeed * dt
                var nz = pos.z + to.z * botMoveSpeed * dt
                nx = max(-limit, min(limit, nx))
                nz = max(-limit, min(limit, nz))
                root.position = SCNVector3(nx, pos.y, nz)
                root.eulerAngles.y = atan2(to.x, to.z)
            }

            if time >= botNextFireAt[index] {
                botShoot(from: root, at: time)
                botNextFireAt[index] = time + botFireCooldown
            }
        }
    }

    private func botShoot(from botRoot: SCNNode, at time: TimeInterval) {
        guard matchEndState == .none else { return }
        let origin = SCNVector3(botRoot.position.x, botRoot.position.y + 1.45, botRoot.position.z)
        let pp = playerRoot.presentation.worldPosition
        let aim = SCNVector3(pp.x, pp.y + 1.0, pp.z)

        let options: [String: Any] = [
            SCNHitTestOption.searchMode.rawValue: SCNHitTestSearchMode.all.rawValue,
            SCNHitTestOption.backFaceCulling.rawValue: false
        ]
        let hits = scene.rootNode.hitTestWithSegment(from: origin, to: aim, options: options)
        for hit in hits {
            if belongsToPlayer(hit.node) {
                applyPlayerDamage(botDamage)
                playHitFeedback()
                return
            }
            if belongsToCover(hit.node) || hit.node.name == "ground" {
                return
            }
        }
    }

    private func applyPlayerDamage(_ amount: Float) {
        guard matchEndState == .none else { return }
        playerHealth = max(0, playerHealth - amount)
        if playerHealth <= 0 {
            matchEndState = .defeat
            isPaused = true
        }
    }

    private func applyReloadIfReady(at time: TimeInterval) {
        guard pendingReload, time >= reloadCompletionTime, ammoInMagazine < magazineCapacity, reserveAmmoCount > 0 else { return }
        let need = magazineCapacity - ammoInMagazine
        let take = min(need, reserveAmmoCount)
        reserveAmmoCount -= take
        ammoInMagazine += take
        pendingReload = false
    }

    /// Сегментный hit-test: учитываются узлы `targetRoot`, `cover`, `ground` (см. обход попадания в игрока).
    @discardableResult
    func tryFire(atTime time: TimeInterval) -> Bool {
        guard !isPaused else { return false }
        guard remainingTargets > 0 else { return false }
        guard matchEndState == .none else { return false }
        applyReloadIfReady(at: time)
        guard time - lastShotTime >= fireCooldown else { return false }

        if ammoInMagazine <= 0 {
            if reserveAmmoCount > 0, !pendingReload {
                pendingReload = true
                reloadCompletionTime = time + reloadDuration
            }
            return false
        }

        lastShotTime = time
        ammoInMagazine -= 1
        playShotSound()
        showMuzzleFlash(at: time)

        let transform = cameraRig.presentation.worldTransform
        let origin = SCNVector3(transform.m41, transform.m42, transform.m43)
        let direction = SCNVector3(-transform.m31, -transform.m32, -transform.m33)
        let targetPoint = SCNVector3(
            origin.x + direction.x * 140,
            origin.y + direction.y * 140,
            origin.z + direction.z * 140
        )

        let options: [String: Any] = [
            SCNHitTestOption.searchMode.rawValue: SCNHitTestSearchMode.all.rawValue,
            SCNHitTestOption.backFaceCulling.rawValue: false
        ]

        let hits = scene.rootNode.hitTestWithSegment(from: origin, to: targetPoint, options: options)
        for hit in hits {
            if belongsToPlayer(hit.node) {
                continue
            }
            if let targetRoot = targetRoot(for: hit.node) {
                targetRoot.removeFromParentNode()
                score += 1
                if remainingTargets == 0 {
                    matchEndState = .victory
                    isPaused = true
                }
                return true
            }
            if belongsToCover(hit.node) || hit.node.name == "ground" {
                return true
            }
        }

        return true
    }

    private func showMuzzleFlash(at time: TimeInterval) {
        muzzleFlashNode?.removeFromParentNode()
        let ball = SCNSphere(radius: 0.07)
        ball.firstMaterial?.lightingModel = .constant
        ball.firstMaterial?.diffuse.contents = UIColor(red: 1, green: 0.94, blue: 0.72, alpha: 1)
        let n = SCNNode(geometry: ball)
        n.position = SCNVector3(0.32, -0.22, -0.75)
        cameraNode.addChildNode(n)
        muzzleFlashNode = n
        muzzleFlashEndTime = time + 0.042
    }

    private func playShotSound() {
        AudioServicesPlaySystemSound(1104)
    }

    private func playHitFeedback() {
        AudioServicesPlaySystemSound(1520)
    }

    private func targetRoot(for node: SCNNode) -> SCNNode? {
        var current: SCNNode? = node
        while let value = current {
            if value.name == "targetRoot" {
                return value
            }
            current = value.parent
        }
        return nil
    }

    private func belongsToPlayer(_ node: SCNNode) -> Bool {
        var current: SCNNode? = node
        while let value = current {
            if value === playerRoot { return true }
            current = value.parent
        }
        return false
    }

    private func belongsToCover(_ node: SCNNode) -> Bool {
        var current: SCNNode? = node
        while let value = current {
            if value.name == "cover" { return true }
            current = value.parent
        }
        return false
    }
}
