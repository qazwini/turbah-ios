import RealityKit
import SwiftUI

/// Builds the RealityKit content for the AR scene.
@MainActor
enum TurbahEntityFactory {
    /// A round Karbala-clay turbah: 6 cm across, 1.1 cm thick, with softened edges.
    /// The entity's origin is at the centre of its base, so it can be dropped straight onto a plane.
    static func makeTurbah() -> Entity {
        let radius: Float = 0.03
        let thickness: Float = 0.011

        let mesh: MeshResource
        do {
            var options = MeshResource.ShapeExtrusionOptions()
            options.extrusionMethod = .linear(depth: thickness)
            options.chamferRadius = 0.0025
            options.chamferMode = .both
            options.boundaryResolution = .uniformSegmentsPerSpan(segmentCount: 24)
            let circle = Path(ellipseIn: CGRect(
                x: -CGFloat(radius), y: -CGFloat(radius),
                width: CGFloat(radius * 2), height: CGFloat(radius * 2)
            ))
            mesh = try MeshResource(extruding: circle, extrusionOptions: options)
        } catch {
            mesh = .generateCylinder(height: thickness, radius: radius)
        }

        var clay = PhysicallyBasedMaterial()
        clay.baseColor = .init(tint: UIColor(red: 0.58, green: 0.47, blue: 0.39, alpha: 1))
        clay.roughness = .init(floatLiteral: 0.94)
        clay.metallic = .init(floatLiteral: 0)

        let model = ModelEntity(mesh: mesh, materials: [clay])
        model.components.set(GroundingShadowComponent(castsShadow: true))

        let container = Entity()
        container.addChild(model)

        // Extruded meshes are built in the XY plane and extruded along +Z, so the disc stands on
        // its edge. Rotate it to lie flat (the fallback cylinder is already flat), then sit it on y = 0.
        let bounds = model.visualBounds(relativeTo: container)
        if bounds.extents.y > bounds.extents.z {
            model.orientation = simd_quatf(angle: -.pi / 2, axis: [1, 0, 0])
        }
        let flatBounds = model.visualBounds(relativeTo: container)
        model.position.y -= flatBounds.min.y
        return container
    }

    /// A soft gold glow that sits on the floor beneath the turbah.
    static func makeHalo() -> Entity {
        let size: Float = 0.22
        let plane = ModelEntity(
            mesh: .generatePlane(width: size, depth: size),
            materials: [glowMaterial(opacity: 0.55)]
        )
        plane.position.y = 0.001
        return plane
    }

    /// One dot of the path leading from the user to the turbah.
    static func makePathDot(opacity: Float) -> Entity {
        let size: Float = 0.035
        let dot = ModelEntity(
            mesh: .generatePlane(width: size, depth: size),
            materials: [glowMaterial(opacity: opacity)]
        )
        dot.position.y = 0.001
        return dot
    }

    // MARK: - Materials

    private static var cachedGlowTexture: TextureResource?

    private static func glowMaterial(opacity: Float) -> UnlitMaterial {
        var material = UnlitMaterial(color: UIColor(red: 0.70, green: 0.58, blue: 1.0, alpha: 1))
        if let texture = glowTexture() {
            material.color = .init(tint: UIColor(red: 0.70, green: 0.58, blue: 1.0, alpha: 1), texture: .init(texture))
        }
        material.blending = .transparent(opacity: .init(floatLiteral: opacity))
        return material
    }

    /// A white radial gradient, rendered once with `ImageRenderer`.
    private static func glowTexture() -> TextureResource? {
        if let cachedGlowTexture { return cachedGlowTexture }
        let renderer = ImageRenderer(content: GlowSprite())
        renderer.scale = 1
        guard let image = renderer.cgImage,
              let texture = try? TextureResource(image: image, options: .init(semantic: .color))
        else { return nil }
        cachedGlowTexture = texture
        return texture
    }
}

/// The source image for the glow texture.
private struct GlowSprite: View {
    var body: some View {
        RadialGradient(
            colors: [.white, .white.opacity(0.45), .white.opacity(0)],
            center: .center,
            startRadius: 0,
            endRadius: 128
        )
        .frame(width: 256, height: 256)
    }
}
