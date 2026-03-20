// HemisphereVideoEntity.swift
// Generates a 180° hemisphere mesh and projects the MV-HEVC video onto it.

import RealityKit
import AVFoundation
import simd

/// Builds and manages the inside-out hemisphere geometry used for
/// 180° immersive video playback.
///
/// The mesh is a UV-sphere clipped to the front hemisphere (θ: 0…π, φ: 0…π)
/// and rendered with normals facing inward so the viewer sits at the center.
enum HemisphereVideoEntity {

    /// Sphere radius in meters – large enough to fill the immersive space.
    private static let radius: Float = 10.0

    /// Mesh tessellation (latitude × longitude segments).
    private static let latSegments  = 64
    private static let lonSegments  = 128

    // MARK: – Build

    /// Creates the hemisphere entity with an initial blank material.
    @MainActor
    static func build(player: SpatialVideoPlayer) -> Entity {
        let entity = Entity()
        entity.name = "HemisphereVideo"

        let mesh = generateHemisphereMesh()
        let material = buildVideoMaterial(player: player)

        let modelComponent = ModelComponent(mesh: mesh, materials: [material])
        entity.components.set(modelComponent)

        // Center at the user's head position.
        entity.position = .zero

        return entity
    }

    // MARK: – Update material

    /// Hot-swaps the video material when the player loads a new item.
    @MainActor
    static func updateMaterial(on entity: Entity, player: SpatialVideoPlayer) {
        guard var model = entity.components[ModelComponent.self] else { return }
        let material = buildVideoMaterial(player: player)
        model.materials = [material]
        entity.components.set(model)
    }

    // MARK: – Video material

    @MainActor
    private static func buildVideoMaterial(player: SpatialVideoPlayer) -> any Material {
        var material = VideoMaterial(avPlayer: player.avPlayer)
        // The VideoMaterial on visionOS automatically handles MV-HEVC
        // stereo rendering when the AVPlayer's current item carries
        // a multiview HEVC track. No additional stereo configuration
        // is needed – the system routes left/right eye views natively.
        return material
    }

    // MARK: – Hemisphere mesh generation

    /// Generates an inside-out half-sphere (front hemisphere).
    ///
    /// UV mapping:
    ///   u → longitude  [0, 1] maps to [-90°, +90°] horizontal
    ///   v → latitude   [0, 1] maps to [-90°, +90°] vertical
    private static func generateHemisphereMesh() -> MeshResource {
        var positions:  [SIMD3<Float>] = []
        var normals:    [SIMD3<Float>] = []
        var uvs:        [SIMD2<Float>] = []
        var indices:    [UInt32]       = []

        let latF = Float(latSegments)
        let lonF = Float(lonSegments)

        for lat in 0...latSegments {
            // θ goes from 0 (top) to π (bottom).
            let theta = Float.pi * Float(lat) / latF
            let sinT  = sin(theta)
            let cosT  = cos(theta)

            for lon in 0...lonSegments {
                // φ goes from 0 to π (front hemisphere only – 180°).
                let phi  = Float.pi * Float(lon) / lonF
                let sinP = sin(phi)
                let cosP = cos(phi)

                // Position on sphere surface.
                let x = radius * sinT * sinP
                let y = radius * cosT
                let z = -radius * sinT * cosP  // negative Z = forward

                positions.append(SIMD3(x, y, z))

                // Inward-facing normal.
                normals.append(-normalize(SIMD3(x, y, z)))

                // UV.
                let u = Float(lon) / lonF
                let v = Float(lat) / latF
                uvs.append(SIMD2(u, v))
            }
        }

        // Triangle indices (CW winding for inside-out rendering).
        let stride = lonSegments + 1
        for lat in 0..<latSegments {
            for lon in 0..<lonSegments {
                let tl = UInt32(lat * stride + lon)
                let tr = tl + 1
                let bl = UInt32((lat + 1) * stride + lon)
                let br = bl + 1

                // Two triangles per quad – wound CW for inward normals.
                indices.append(contentsOf: [tl, bl, tr])
                indices.append(contentsOf: [tr, bl, br])
            }
        }

        var descriptor = MeshDescriptor(name: "Hemisphere180")
        descriptor.positions = MeshBuffer(positions)
        descriptor.normals   = MeshBuffer(normals)
        descriptor.textureCoordinates = MeshBuffer(uvs)
        descriptor.primitives = .triangles(indices)

        return try! MeshResource.generate(from: [descriptor])
    }
}
