//
//  MaterialHelpers.swift
//  Шутер — единый stylized PBR для SceneKit
//

import UIKit
import SceneKit

enum MaterialFactory {

    static func pbr(diffuse: UIColor, roughness: CGFloat, metalness: CGFloat = 0.05) -> SCNMaterial {
        let m = SCNMaterial()
        m.lightingModel = .physicallyBased
        m.diffuse.contents = diffuse
        m.roughness.contents = roughness
        m.metalness.contents = metalness
        return m
    }

    static func applyPBR(_ geometry: SCNGeometry, materials: [SCNMaterial]) {
        geometry.materials = materials
    }
}
