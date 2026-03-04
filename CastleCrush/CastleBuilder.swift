import RealityKit
import UIKit

struct CastleBuilder {
    
    static let blockSize: Float = 0.025
    static let castleScale: Float = 1.0
    
    static func buildCastle() -> Entity {
        let castle = Entity()
        castle.name = "castle_root"
        
        let wallColor = UIColor(red: 0.72, green: 0.58, blue: 0.40, alpha: 1.0)
        let towerColor = UIColor(red: 0.55, green: 0.45, blue: 0.32, alpha: 1.0)
        let roofColor = UIColor(red: 0.6, green: 0.15, blue: 0.15, alpha: 1.0)
        
        let b = blockSize
        
        // Front wall with gate
        for x in 0..<8 {
            for y in 0..<4 {
                if (x == 3 || x == 4) && y < 2 { continue }
                let pos = SIMD3<Float>(Float(x - 4) * b + b/2, Float(y) * b + b/2, -4 * b)
                castle.addChild(makeBlock(size: b, color: wallColor, position: pos, name: "wf_\(x)_\(y)"))
            }
        }
        
        // Back wall
        for x in 0..<8 {
            for y in 0..<4 {
                let pos = SIMD3<Float>(Float(x - 4) * b + b/2, Float(y) * b + b/2, 4 * b)
                castle.addChild(makeBlock(size: b, color: wallColor, position: pos, name: "wb_\(x)_\(y)"))
            }
        }
        
        // Side walls
        for z in 1..<8 {
            for y in 0..<4 {
                let posL = SIMD3<Float>(-4 * b, Float(y) * b + b/2, Float(z - 4) * b + b/2)
                castle.addChild(makeBlock(size: b, color: wallColor, position: posL, name: "wl_\(z)_\(y)"))
                let posR = SIMD3<Float>(4 * b, Float(y) * b + b/2, Float(z - 4) * b + b/2)
                castle.addChild(makeBlock(size: b, color: wallColor, position: posR, name: "wr_\(z)_\(y)"))
            }
        }
        
        // 4 Corner towers
        let towers: [(Float, Float)] = [(-4, -4), (4, -4), (-4, 4), (4, 4)]
        for (i, (tx, tz)) in towers.enumerated() {
            for y in 0..<7 {
                let pos = SIMD3<Float>(tx * b, Float(y) * b + b/2, tz * b)
                castle.addChild(makeBlock(size: b * 1.2, color: towerColor, position: pos, name: "tw_\(i)_\(y)"))
            }
            let roofPos = SIMD3<Float>(tx * b, 7 * b + b/2, tz * b)
            castle.addChild(makeBlock(size: b * 0.8, color: roofColor, position: roofPos, name: "rf_\(i)"))
        }
        
        // Crenellations
        for x in stride(from: 0, to: 8, by: 2) {
            let posF = SIMD3<Float>(Float(x - 4) * b + b/2, 4 * b + b/2, -4 * b)
            castle.addChild(makeBlock(size: b * 0.8, color: wallColor, position: posF, name: "cf_\(x)"))
            let posB = SIMD3<Float>(Float(x - 4) * b + b/2, 4 * b + b/2, 4 * b)
            castle.addChild(makeBlock(size: b * 0.8, color: wallColor, position: posB, name: "cb_\(x)"))
        }
        for z in stride(from: 1, to: 8, by: 2) {
            let posL = SIMD3<Float>(-4 * b, 4 * b + b/2, Float(z - 4) * b + b/2)
            castle.addChild(makeBlock(size: b * 0.8, color: wallColor, position: posL, name: "cl_\(z)"))
            let posR = SIMD3<Float>(4 * b, 4 * b + b/2, Float(z - 4) * b + b/2)
            castle.addChild(makeBlock(size: b * 0.8, color: wallColor, position: posR, name: "cr_\(z)"))
        }
        
        // Central keep
        for x in -1...1 {
            for z in -1...1 {
                for y in 0..<5 {
                    let pos = SIMD3<Float>(Float(x) * b, Float(y) * b + b/2, Float(z) * b)
                    castle.addChild(makeBlock(size: b, color: towerColor, position: pos, name: "kp_\(x)_\(z)_\(y)"))
                }
            }
        }
        let keepRoof = makeBlock(size: b * 1.5, color: roofColor, position: SIMD3<Float>(0, 5 * b + b/2, 0), name: "kp_roof")
        castle.addChild(keepRoof)
        
        return castle
    }
    
    static func makeBlock(size: Float, color: UIColor, position: SIMD3<Float>, name: String) -> ModelEntity {
        let mesh = MeshResource.generateBox(size: size)
        var material = SimpleMaterial()
        material.color = .init(tint: color)
        material.roughness = .float(0.8)
        material.metallic = .float(0.1)
        
        let entity = ModelEntity(mesh: mesh, materials: [material])
        entity.name = name
        entity.position = position
        entity.collision = CollisionComponent(shapes: [.generateBox(size: SIMD3<Float>(repeating: size))])
        
        var physics = PhysicsBodyComponent()
        physics.mode = .static
        physics.massProperties.mass = 0.5
        entity.components.set(physics)
        
        return entity
    }
    
    static func activatePhysicsNearby(castle: Entity, hitPosition: SIMD3<Float>, radius: Float = 0.08) {
        for child in castle.children {
            guard let model = child as? ModelEntity else { continue }
            let dist = distance(model.position, hitPosition)
            if dist < radius {
                var physics = PhysicsBodyComponent()
                physics.mode = .dynamic
                physics.massProperties.mass = 0.3
                model.components.set(physics)
                
                let direction = normalize(model.position - hitPosition)
                let force = direction * Float.random(in: 1.5...4.0)
                model.addForce(force, relativeTo: nil)
                model.addTorque(SIMD3<Float>(
                    Float.random(in: -2...2), Float.random(in: -2...2), Float.random(in: -2...2)
                ), relativeTo: nil)
            }
        }
    }
    
    static func destroyAll(castle: Entity) {
        for child in castle.children {
            guard let model = child as? ModelEntity else { continue }
            var physics = PhysicsBodyComponent()
            physics.mode = .dynamic
            physics.massProperties.mass = 0.2
            model.components.set(physics)
            
            let direction = normalize(model.position - SIMD3<Float>(0, 0.05, 0))
            let force = direction * Float.random(in: 3.0...8.0)
            model.addForce(force, relativeTo: nil)
            model.addTorque(SIMD3<Float>(
                Float.random(in: -5...5), Float.random(in: -5...5), Float.random(in: -5...5)
            ), relativeTo: nil)
        }
    }
}
