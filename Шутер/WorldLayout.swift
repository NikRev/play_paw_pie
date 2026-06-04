//
//  WorldLayout.swift
//  Шутер — раскладка укрытий и декора (детерминированный seed)
//

import UIKit
import SceneKit
import simd

private struct SeedRng {
    private var state: UInt64

    init(seed: UInt64) {
        state = seed == 0 ? 0xC0FFEE : seed
    }

    mutating func nextUInt64() -> UInt64 {
        state = state &* 6364136223846793005 &+ 1442695040888963407
        return state
    }

    mutating func nextUnitFloat() -> Float {
        Float(nextUInt64() % 10_000) / 10_000
    }

    mutating func nextFloat(in range: ClosedRange<Float>) -> Float {
        range.lowerBound + (range.upperBound - range.lowerBound) * nextUnitFloat()
    }
}

enum WorldLayout {

    /// Дополнительные укрытия: низкая стена, контейнер, куча ящиков — внутри арены, без физики у декора за периметром.
    static func addArenaExtras(to parent: SCNNode, arenaHalfExtent: Float, seed: UInt64) {
        var rng = SeedRng(seed: seed)
        let inner = arenaHalfExtent * 0.22
        let outer = arenaHalfExtent * 0.38

        for i in 0..<14 {
            let baseAngle = Float(i) * (.pi * 2 / 14)
            let jitter = rng.nextFloat(in: -0.18 ... 0.18)
            let angle = baseAngle + jitter
            let radius = rng.nextFloat(in: inner ... outer)
            let x = cos(angle) * radius
            let z = sin(angle) * radius
            let y: Float = 0
            let kind = Int(rng.nextUInt64() % 3)

            let node: SCNNode
            switch kind {
            case 0:
                node = makeLowWall(length: CGFloat(rng.nextFloat(in: 2.4 ... 4.2)), facingAngle: angle + .pi * 0.5)
            case 1:
                node = makeShippingContainer(tint: rngContainerColor(&rng))
            default:
                node = makeCrateStack(seed: rng.nextUInt64())
            }
            node.position = SCNVector3(x, y, z)
            node.eulerAngles.y = rng.nextFloat(in: 0 ... (.pi * 2))
            parent.addChildNode(node)
        }
    }

    private static func rngContainerColor(_ rng: inout SeedRng) -> UIColor {
        let palette: [UIColor] = [
            UIColor(red: 0.35, green: 0.42, blue: 0.48, alpha: 1),
            UIColor(red: 0.52, green: 0.38, blue: 0.22, alpha: 1),
            UIColor(red: 0.44, green: 0.22, blue: 0.20, alpha: 1)
        ]
        return palette[Int(rng.nextUInt64() % UInt64(palette.count))]
    }

    static func makeLowWall(length: CGFloat, facingAngle: Float) -> SCNNode {
        let wall = SCNBox(width: length, height: 0.85, length: 0.35, chamferRadius: 0.04)
        wall.firstMaterial = MaterialFactory.pbr(
            diffuse: UIColor(red: 0.38, green: 0.36, blue: 0.34, alpha: 1),
            roughness: 0.9,
            metalness: 0.02
        )
        let node = SCNNode(geometry: wall)
        node.name = "cover"
        node.castsShadow = true
        node.eulerAngles.y = facingAngle
        return node
    }

    static func makeShippingContainer(tint: UIColor) -> SCNNode {
        let box = SCNBox(width: 4.2, height: 2.2, length: 2.0, chamferRadius: 0.06)
        box.firstMaterial = MaterialFactory.pbr(diffuse: tint, roughness: 0.78, metalness: 0.35)
        let node = SCNNode(geometry: box)
        node.position = SCNVector3(0, 1.1, 0)
        node.name = "cover"
        node.castsShadow = true
        return node
    }

    static func makeCrateStack(seed: UInt64) -> SCNNode {
        var rng = SeedRng(seed: seed)
        let root = SCNNode()
        root.name = "cover"

        let crateColor = UIColor(red: 0.42, green: 0.30, blue: 0.18, alpha: 1)
        func crate(_ w: CGFloat, h: CGFloat, l: CGFloat, pos: SCNVector3) {
            let g = SCNBox(width: w, height: h, length: l, chamferRadius: 0.04)
            g.firstMaterial = MaterialFactory.pbr(diffuse: crateColor, roughness: 0.9, metalness: 0.02)
            let n = SCNNode(geometry: g)
            n.position = pos
            n.name = "cover"
            n.castsShadow = true
            root.addChildNode(n)
        }

        crate(1.4, h: 1.0, l: 1.4, pos: SCNVector3(0, 0.5, 0))
        if rng.nextUnitFloat() > 0.35 {
            crate(1.1, h: 0.9, l: 1.1, pos: SCNVector3(0.55, 0.45, 0.35))
        }
        if rng.nextUnitFloat() > 0.5 {
            crate(0.9, h: 0.7, l: 0.9, pos: SCNVector3(-0.45, 0.85, -0.2))
        }
        return root
    }

    /// Низкие силуэты за периметром (без коллайдеров — только визуал).
    static func addDistantSilhouettes(to root: SCNNode, arenaHalfExtent: Float) {
        let ring = arenaHalfExtent + 14
        for i in 0..<20 {
            let angle = Float(i) * (.pi * 2 / 20)
            let x = cos(angle) * ring
            let z = sin(angle) * ring
            let tree = makeTreeSilhouette()
            tree.position = SCNVector3(x, 0, z)
            tree.eulerAngles.y = angle * 1.37
            root.addChildNode(tree)
        }

        let backdrop = SCNPlane(width: CGFloat(arenaHalfExtent * 2.8), height: 12)
        backdrop.firstMaterial = MaterialFactory.pbr(
            diffuse: UIColor(red: 0.10, green: 0.13, blue: 0.11, alpha: 1),
            roughness: 1,
            metalness: 0
        )
        let backdropNode = SCNNode(geometry: backdrop)
        backdropNode.position = SCNVector3(0, 6, -arenaHalfExtent - 32)
        backdropNode.renderingOrder = -5
        root.addChildNode(backdropNode)
    }

    private static func makeTreeSilhouette() -> SCNNode {
        let trunk = SCNCylinder(radius: 0.22, height: 1.4)
        trunk.firstMaterial = MaterialFactory.pbr(
            diffuse: UIColor(red: 0.22, green: 0.16, blue: 0.12, alpha: 1),
            roughness: 0.95,
            metalness: 0
        )
        let trunkNode = SCNNode(geometry: trunk)
        trunkNode.position = SCNVector3(0, 0.7, 0)

        let foliage = SCNCone(topRadius: 0, bottomRadius: 1.6, height: 3.2)
        foliage.firstMaterial = MaterialFactory.pbr(
            diffuse: UIColor(red: 0.12, green: 0.32, blue: 0.22, alpha: 1),
            roughness: 0.88,
            metalness: 0
        )
        let foliageNode = SCNNode(geometry: foliage)
        foliageNode.position = SCNVector3(0, 2.6, 0)

        let group = SCNNode()
        group.addChildNode(trunkNode)
        group.addChildNode(foliageNode)
        return group
    }

    /// Лёгкий холм — наклонная плоскость, имя `ground` для hit-test как у пола.
    static func addGentleHill(to parent: SCNNode) {
        let hill = SCNBox(width: 22, height: 0.12, length: 18, chamferRadius: 0.2)
        hill.firstMaterial = MaterialFactory.pbr(
            diffuse: UIColor(red: 0.22, green: 0.26, blue: 0.20, alpha: 1),
            roughness: 0.96,
            metalness: 0.02
        )
        let node = SCNNode(geometry: hill)
        node.position = SCNVector3(-22, 0.05, 12)
        node.eulerAngles.z = -0.07
        node.name = "ground"
        parent.addChildNode(node)
    }
}
