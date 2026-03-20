// MixRoomEnvironment.swift
// Vibe-graphics environment inspired by TheMixRoom.club.
//
// Creates a branded ambient skybox that surrounds the viewer outside
// the 180° video hemisphere — providing a cohesive "studio" feel
// behind and around the content.

import RealityKit
import SwiftUI
import simd

/// Builds the MixRoom environment — a dark, stylised studio skybox
/// with subtle animated accent lighting inspired by TheMixRoom.club branding.
///
/// Visual language:
///   - Deep charcoal / near-black base (studio darkness)
///   - Neon-amber accent ring at the horizon (brand colour #F5A623)
///   - Soft purple/violet bloom above (brand secondary #7B2FBE)
///   - Subtle particle drift (floating motes) for depth
enum MixRoomEnvironment {

    // MARK: – Brand palette

    /// TheMixRoom.club primary accent – warm amber.
    private static let accentAmber  = SIMD3<Float>(0.96, 0.65, 0.14)  // #F5A623
    /// Secondary – deep violet.
    private static let accentViolet = SIMD3<Float>(0.48, 0.18, 0.75)  // #7B2FBE
    /// Base studio black.
    private static let studioBlack  = SIMD3<Float>(0.04, 0.04, 0.06)

    // MARK: – Skybox sphere

    /// Radius of the environment sphere – slightly larger than the video hemisphere.
    private static let envRadius: Float = 12.0
    private static let segments = 48

    // MARK: – Build

    /// Assembles the full environment entity hierarchy.
    @MainActor
    static func build() -> Entity {
        let root = Entity()
        root.name = "MixRoomEnvironment"

        // 1. Rear skybox sphere (covers the 180° behind the viewer).
        let skybox = buildSkyboxEntity()
        root.addChild(skybox)

        // 2. Horizon accent ring.
        let ring = buildHorizonRing()
        root.addChild(ring)

        // 3. Ambient floor disc (subtle ground reference).
        let floor = buildFloorDisc()
        root.addChild(floor)

        // 4. Floating particle motes.
        let particles = buildParticleField()
        root.addChild(particles)

        return root
    }

    // MARK: – Skybox (rear hemisphere)

    /// A rear-facing hemisphere that fills the space behind the video dome.
    @MainActor
    private static func buildSkyboxEntity() -> Entity {
        let entity = Entity()
        entity.name = "Skybox"

        var positions:  [SIMD3<Float>] = []
        var normals:    [SIMD3<Float>] = []
        var uvs:        [SIMD2<Float>] = []
        var indices:    [UInt32]       = []

        let latF = Float(segments)
        let lonF = Float(segments)

        for lat in 0...segments {
            let theta = Float.pi * Float(lat) / latF
            let sinT = sin(theta)
            let cosT = cos(theta)

            for lon in 0...segments {
                // φ from π to 2π → rear hemisphere only.
                let phi  = Float.pi + Float.pi * Float(lon) / lonF
                let sinP = sin(phi)
                let cosP = cos(phi)

                let x = envRadius * sinT * sinP
                let y = envRadius * cosT
                let z = -envRadius * sinT * cosP

                positions.append(SIMD3(x, y, z))
                normals.append(-normalize(SIMD3(x, y, z)))
                uvs.append(SIMD2(Float(lon) / lonF, Float(lat) / latF))
            }
        }

        let stride = segments + 1
        for lat in 0..<segments {
            for lon in 0..<segments {
                let tl = UInt32(lat * stride + lon)
                let tr = tl + 1
                let bl = UInt32((lat + 1) * stride + lon)
                let br = bl + 1
                indices.append(contentsOf: [tl, bl, tr])
                indices.append(contentsOf: [tr, bl, br])
            }
        }

        var descriptor = MeshDescriptor(name: "RearSkybox")
        descriptor.positions = MeshBuffer(positions)
        descriptor.normals   = MeshBuffer(normals)
        descriptor.textureCoordinates = MeshBuffer(uvs)
        descriptor.primitives = .triangles(indices)

        let mesh = try! MeshResource.generate(from: [descriptor])

        // Dark studio material with subtle emissive gradient.
        var material = UnlitMaterial()
        material.color = .init(
            tint: .init(
                red: CGFloat(studioBlack.x),
                green: CGFloat(studioBlack.y),
                blue: CGFloat(studioBlack.z),
                alpha: 1
            )
        )

        entity.components.set(ModelComponent(mesh: mesh, materials: [material]))
        return entity
    }

    // MARK: – Horizon accent ring

    /// A thin torus at eye-level emitting the brand amber glow.
    @MainActor
    private static func buildHorizonRing() -> Entity {
        let entity = Entity()
        entity.name = "HorizonRing"

        // Build a thin ring from a generated torus mesh.
        let ringMesh = MeshResource.generateCylinder(height: 0.02, radius: envRadius - 0.1)

        var material = UnlitMaterial()
        material.color = .init(
            tint: .init(
                red: CGFloat(accentAmber.x),
                green: CGFloat(accentAmber.y),
                blue: CGFloat(accentAmber.z),
                alpha: 0.6
            )
        )

        entity.components.set(ModelComponent(mesh: ringMesh, materials: [material]))

        // Position at viewer eye height.
        entity.position = SIMD3(0, 0, 0)

        return entity
    }

    // MARK: – Floor disc

    /// Subtle dark floor plane giving spatial grounding.
    @MainActor
    private static func buildFloorDisc() -> Entity {
        let entity = Entity()
        entity.name = "FloorDisc"

        let mesh = MeshResource.generatePlane(width: envRadius * 2, depth: envRadius * 2)

        var material = UnlitMaterial()
        material.color = .init(
            tint: .init(red: 0.03, green: 0.03, blue: 0.05, alpha: 0.8)
        )

        entity.components.set(ModelComponent(mesh: mesh, materials: [material]))
        entity.position = SIMD3(0, -1.6, 0) // ~floor level below head

        return entity
    }

    // MARK: – Particle field

    /// Floating mote particles for ambient depth.
    @MainActor
    private static func buildParticleField() -> Entity {
        let entity = Entity()
        entity.name = "AmbientParticles"

        // Use RealityKit's ParticleEmitterComponent for subtle floating motes.
        var emitter = ParticleEmitterComponent()

        emitter.mainEmitter.birthRate = 8
        emitter.mainEmitter.lifeSpan = 12
        emitter.mainEmitter.size = 0.005
        emitter.speed = 0.02

        emitter.mainEmitter.color = .constant(
            .single(.init(
                red: CGFloat(accentViolet.x),
                green: CGFloat(accentViolet.y),
                blue: CGFloat(accentViolet.z),
                alpha: 0.3
            ))
        )

        // Emit in a sphere behind the viewer.
        emitter.emitterShape = .sphere
        emitter.emitterShapeSize = SIMD3(8, 4, 8)

        entity.components.set(emitter)
        entity.position = SIMD3(0, 0, 2) // behind viewer

        return entity
    }
}
