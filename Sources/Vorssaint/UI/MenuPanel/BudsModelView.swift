// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import AppKit
import SceneKit
import SwiftUI

/// The OnePlus Buds 3 in 3D. `Tools/make-buds-model.py` makes the model; there
/// are no pictures of the product anywhere in the app.
struct BudsModelView: NSViewRepresentable {
    enum Pose {
        /// Left bud, case and right bud side by side, each in a third of the
        /// width. Any of them can be spun with the pointer.
        case set
        /// The two buds close together, for the island. They turn once around
        /// as they arrive.
        case pair
    }

    let pose: Pose
    /// Connected. Otherwise the model stands in the dark.
    var isLit = true
    var caseIsCharging = false

    func makeNSView(context: Context) -> BudsStage {
        let stage = BudsStage(pose: pose, stillness: context.environment.accessibilityReduceMotion)
        stage.configure(isLit: isLit, caseIsCharging: caseIsCharging)
        return stage
    }

    func updateNSView(_ stage: BudsStage, context: Context) {
        stage.configure(isLit: isLit, caseIsCharging: caseIsCharging)
    }

    /// Reads the model ahead of its first use, off the main thread.
    static func warmUp() { BudsModel.load { _ in } }
}

/// The parsed model with its materials, shared by every view that shows it.
private enum BudsModel {
    private static var root: SCNNode?
    private static var isLoading = false
    private static var waiting: [(SCNNode) -> Void] = []

    /// Main thread only, and so is `completion`.
    static func load(_ completion: @escaping (SCNNode) -> Void) {
        if let root { return completion(root) }
        waiting.append(completion)
        guard !isLoading else { return }
        isLoading = true
        DispatchQueue.global(qos: .userInitiated).async {
            let loaded = Bundle.main.url(forResource: "buds", withExtension: "usdc")
                .flatMap { try? SCNScene(url: $0) }
                .map { dressed($0.rootNode) }
            _ = surroundings
            DispatchQueue.main.async {
                isLoading = false
                root = loaded
                let ready = waiting
                waiting = []
                if let loaded { ready.forEach { $0(loaded) } }
            }
        }
    }

    private struct Finish {
        let white: CGFloat, metalness: CGFloat, roughness: CGFloat
    }

    /// Metallic Gray, the black one: a polished gunmetal stem on a soft black
    /// body, and a satin black case.
    private static let finishes: [String: Finish] = [
        "shell": Finish(white: 0.38, metalness: 1, roughness: 0.16),
        "ear": Finish(white: 0.055, metalness: 0, roughness: 0.55),
        "foot": Finish(white: 0.03, metalness: 0, roughness: 0.5),
        "pad": Finish(white: 0.55, metalness: 1, roughness: 0.38),
        "slot": Finish(white: 0.01, metalness: 0, roughness: 0.7),
        "contact": Finish(white: 0.85, metalness: 1, roughness: 0.3),
        "contact2": Finish(white: 0.85, metalness: 1, roughness: 0.3),
        "sensor": Finish(white: 0.01, metalness: 0, roughness: 0.4),
        "tip": Finish(white: 0.045, metalness: 0, roughness: 0.62),
        "lid": Finish(white: 0.05, metalness: 0.35, roughness: 0.4),
        "base": Finish(white: 0.05, metalness: 0.35, roughness: 0.4),
        "seam": Finish(white: 0.01, metalness: 0, roughness: 0.8),
        "latch": Finish(white: 0.02, metalness: 0, roughness: 0.7),
        "lamp": Finish(white: 0.02, metalness: 0, roughness: 0.6),
    ]

    private static func dressed(_ root: SCNNode) -> SCNNode {
        root.enumerateHierarchy { node, _ in
            // A part's mesh can sit one node below the part's own name.
            guard let geometry = node.geometry,
                  let finish = node.name.flatMap({ finishes[$0] }) ?? node.parent?.name.flatMap({ finishes[$0] })
            else { return }
            let material = SCNMaterial()
            material.lightingModel = .physicallyBased
            material.diffuse.contents = NSColor(white: finish.white, alpha: 1)
            material.metalness.contents = finish.metalness
            material.roughness.contents = finish.roughness
            geometry.materials = [material]
        }
        return root
    }

    /// What the metal reflects: a dim room with soft boxes around the buds.
    static let surroundings: CGImage? = {
        let size = CGSize(width: 512, height: 256)
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
              let context = CGContext(data: nil, width: Int(size.width), height: Int(size.height),
                                      bitsPerComponent: 8, bytesPerRow: 0, space: space,
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue),
              let room = CGGradient(colorsSpace: space,
                                    colors: [0.26, 0.12, 0.55].map { CGColor(gray: $0, alpha: 1) } as CFArray,
                                    locations: [0, 0.5, 1]) else { return nil }
        context.drawLinearGradient(room, start: .zero, end: CGPoint(x: 0, y: size.height), options: [])
        let boxes: [(x: CGFloat, y: CGFloat, width: CGFloat, height: CGFloat, white: CGFloat, blur: CGFloat)] = [
            (0.05, 0.28, 0.07, 0.56, 1, 10), (0.20, 0.66, 0.60, 0.20, 0.9, 22),
            (0.40, 0.30, 0.05, 0.50, 0.95, 10), (0.88, 0.30, 0.07, 0.46, 0.9, 10),
        ]
        for box in boxes {
            let light = CGColor(gray: box.white, alpha: 1)
            let frame = CGRect(x: box.x * size.width, y: box.y * size.height,
                               width: box.width * size.width, height: box.height * size.height)
            context.saveGState()
            context.setShadow(offset: .zero, blur: box.blur, color: light)
            context.setFillColor(light)
            context.addPath(CGPath(roundedRect: frame, cornerWidth: 8, cornerHeight: 8, transform: nil))
            context.fillPath()
            context.restoreGState()
        }
        return context.makeImage()
    }()
}

/// Hosts the 3D view. The model loads off the main thread and the view joins
/// only once its shaders are ready, so opening the tab never waits for it.
/// Nothing renders while nothing moves.
final class BudsStage: NSView {
    private struct Piece {
        let node: SCNNode
        /// Pitch, yaw and roll it comes back to.
        let rest: SCNVector3
    }

    private static let rad = CGFloat.pi / 180
    private let pose: BudsModelView.Pose
    private let stillness: Bool
    private var view: SCNView?
    private var hasStarted = false
    private var pieces: [Piece] = []
    private var lamp: SCNMaterial?
    private var isLit = true
    private var caseIsCharging = false

    private var held: Piece?
    private var spin: CGFloat = 0
    private var lastDrag: (time: TimeInterval, x: CGFloat, y: CGFloat) = (0, 0, 0)
    private var motions = 0

    init(pose: BudsModelView.Pose, stillness: Bool) {
        self.pose = pose
        self.stillness = stillness
        super.init(frame: .zero)
        wantsLayer = true
        setAccessibilityElement(false)
    }

    required init?(coder: NSCoder) { nil }

    func configure(isLit: Bool, caseIsCharging: Bool) {
        let woke = isLit && !self.isLit
        self.isLit = isLit
        self.caseIsCharging = caseIsCharging
        applyLight(animated: true)
        if woke { turnIn() }
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        guard window != nil, !hasStarted else { return }
        hasStarted = true
        BudsModel.load { [weak self] model in self?.build(from: model) }
    }

    // MARK: Scene

    private func build(from model: SCNNode) {
        let scene = SCNScene()
        scene.lightingEnvironment.contents = BudsModel.surroundings
        scene.lightingEnvironment.intensity = 3.4

        let camera = SCNNode()
        camera.camera = SCNCamera()
        // A long lens: the buds at the sides keep the same shape as in the middle.
        camera.camera?.fieldOfView = 9
        camera.camera?.zNear = 50
        camera.camera?.zFar = 900
        camera.position = SCNVector3(0, 0, pose == .set ? 330 : 270)
        scene.rootNode.addChildNode(camera)

        switch pose {
        case .set:
            pieces = [
                piece("left", of: model, x: -42, scale: 1.16, turn: (8, 20, -12)),
                piece("case", of: model, x: 0, scale: 0.68, turn: (-36, 0, 0)),
                piece("right", of: model, x: 42, scale: 1.16, turn: (8, -20, 12)),
            ]
            pieces.forEach { scene.rootNode.addChildNode($0.node) }
        case .pair:
            // One node turns both, the way they would sit in a hand.
            let group = SCNNode()
            group.addChildNode(piece("left", of: model, x: -14, scale: 1, turn: (0, 24, 4)).node)
            group.addChildNode(piece("right", of: model, x: 14, scale: 1, turn: (0, -24, -4)).node)
            group.eulerAngles = SCNVector3(8 * Self.rad, 0, 0)
            scene.rootNode.addChildNode(group)
            pieces = [Piece(node: group, rest: group.eulerAngles)]
        }

        let view = SCNView(frame: bounds)
        view.backgroundColor = .clear
        view.antialiasingMode = .multisampling4X
        view.preferredFramesPerSecond = 120
        view.rendersContinuously = false
        view.autoresizingMask = [.width, .height]
        view.scene = scene
        view.pointOfView = camera
        // Touching the scene before this ends would block the main thread.
        view.prepare([scene]) { [weak self] _ in
            DispatchQueue.main.async { self?.reveal(view) }
        }
    }

    /// A copy of one object, turning around its own middle.
    private func piece(_ name: String, of model: SCNNode, x: CGFloat, scale: CGFloat,
                       turn: (pitch: CGFloat, yaw: CGFloat, roll: CGFloat)) -> Piece {
        let holder = SCNNode()
        if let object = model.childNode(withName: name, recursively: true)?.clone() {
            let (low, high) = object.boundingBox
            object.pivot = SCNMatrix4MakeTranslation((low.x + high.x) / 2, (low.y + high.y) / 2, (low.z + high.z) / 2)
            holder.addChildNode(object)
            if name == "case" { lamp = ownMaterial(ofPart: "lamp", in: object) }
        }
        holder.position = SCNVector3(x, 0, 0)
        holder.scale = SCNVector3(scale, scale, scale)
        holder.eulerAngles = SCNVector3(turn.pitch * Self.rad, turn.yaw * Self.rad, turn.roll * Self.rad)
        return Piece(node: holder, rest: holder.eulerAngles)
    }

    /// Clones share geometry; the lamp changes per view, so it gets its own.
    private func ownMaterial(ofPart name: String, in object: SCNNode) -> SCNMaterial? {
        guard let part = object.childNode(withName: name, recursively: true),
              let node = part.geometry != nil ? part : part.childNodes.first(where: { $0.geometry != nil }),
              let geometry = node.geometry?.copy() as? SCNGeometry,
              let material = geometry.firstMaterial?.copy() as? SCNMaterial else { return nil }
        geometry.materials = [material]
        node.geometry = geometry
        return material
    }

    private func reveal(_ view: SCNView) {
        guard self.view == nil else { return }
        self.view = view
        view.frame = bounds
        view.alphaValue = 0
        addSubview(view)
        applyLight(animated: true)
        #if VORSSAINT_DEVELOPMENT
        if PanelLayout.snapshotForcedSection != nil {
            // The snapshot probe reads views, not Metal layers.
            let picture = NSImageView(frame: bounds)
            picture.image = view.snapshot()
            picture.alphaValue = isLit ? 1 : 0.4
            picture.autoresizingMask = [.width, .height]
            addSubview(picture)
            view.isHidden = true
            return
        }
        #endif
        turnIn()
    }

    private func applyLight(animated: Bool) {
        guard let view else { return }
        lamp?.emission.contents = caseIsCharging ? NSColor(srgbRed: 0.1, green: 0.85, blue: 0.3, alpha: 1) : NSColor.black
        let level: CGFloat = isLit ? 1 : 0.4
        guard view.alphaValue != level else { return }
        NSAnimationContext.runAnimationGroup { context in
            context.duration = animated ? 0.3 : 0
            view.animator().alphaValue = level
        }
    }

    // MARK: Motion

    private func turnIn() {
        guard view != nil, !stillness else { return }
        for (index, piece) in pieces.enumerated() {
            let away: CGFloat = pose == .set ? -75 : -400
            settle(piece, yawOffset: away * Self.rad, pitchOffset: 0, velocity: 0,
                   stiffness: pose == .set ? 34 : 9, delay: 0.07 * Double(index))
        }
    }

    /// Lets a piece go: a slightly underdamped spring takes it back to rest.
    private func settle(_ piece: Piece, yawOffset: CGFloat, pitchOffset: CGFloat, velocity: CGFloat,
                        stiffness: CGFloat, delay: TimeInterval = 0) {
        let node = piece.node, rest = piece.rest
        let omega = stiffness.squareRoot(), zeta: CGFloat = 0.72
        let damped = omega * (1 - zeta * zeta).squareRoot()
        func position(_ start: CGFloat, _ speed: CGFloat, _ time: CGFloat) -> CGFloat {
            exp(-zeta * omega * time)
                * (start * cos(damped * time) + (speed + zeta * omega * start) / damped * sin(damped * time))
        }
        func place(_ time: CGFloat) {
            node.eulerAngles = SCNVector3(rest.x + position(pitchOffset, 0, time),
                                          rest.y + position(yawOffset, velocity, time), rest.z)
        }
        let duration = TimeInterval(7 / (zeta * omega))
        stop(node)
        place(0)
        play(true)
        node.runAction(.sequence([
            .wait(duration: delay),
            .customAction(duration: duration) { _, time in place(time) },
        ])) { [weak self] in
            node.eulerAngles = rest
            DispatchQueue.main.async { self?.play(false) }
        }
    }

    /// Catches a piece in motion where it is. A removed action never reports
    /// its end, so this counts it out.
    private func stop(_ node: SCNNode) {
        guard node.hasActions else { return }
        node.removeAllActions()
        play(false)
    }

    /// Counts the pieces in motion, and renders frames only while there are any.
    private func play(_ starts: Bool) {
        motions = max(0, motions + (starts ? 1 : -1))
        view?.isPlaying = motions > 0
    }

    // MARK: Pointer

    override func hitTest(_ point: NSPoint) -> NSView? {
        guard pose == .set, view != nil, let superview, bounds.contains(convert(point, from: superview)) else { return nil }
        return self
    }

    override func resetCursorRects() {
        if pose == .set { addCursorRect(bounds, cursor: .openHand) }
    }

    override func mouseDown(with event: NSEvent) {
        let place = convert(event.locationInWindow, from: nil)
        let index = min(pieces.count - 1, max(0, Int(place.x / max(1, bounds.width) * CGFloat(pieces.count))))
        guard pieces.indices.contains(index) else { return }
        let piece = pieces[index]
        stop(piece.node)
        held = piece
        spin = 0
        lastDrag = (event.timestamp, place.x, place.y)
        NSCursor.closedHand.push()
        PanelHaptics.tap()
    }

    override func mouseDragged(with event: NSEvent) {
        guard let held else { return }
        let place = convert(event.locationInWindow, from: nil)
        let across = (place.x - lastDrag.x) * 0.022, up = (place.y - lastDrag.y) * 0.012
        let elapsed = event.timestamp - lastDrag.time
        var turn = held.node.eulerAngles
        turn.y += across
        // Tipping resists; spinning does not.
        turn.x = held.rest.x + min(0.6, max(-0.6, turn.x - held.rest.x - up))
        held.node.eulerAngles = turn
        if elapsed > 0 { spin = spin * 0.4 + across / CGFloat(elapsed) * 0.6 }
        lastDrag = (event.timestamp, place.x, place.y)
    }

    override func mouseUp(with event: NSEvent) {
        guard let held else { return }
        self.held = nil
        NSCursor.pop()
        // A pause before letting go means no throw.
        let speed = event.timestamp - lastDrag.time > 0.08 ? 0 : min(26, max(-26, spin))
        // Whole turns are dropped, so it comes back the short way.
        let turned = held.node.eulerAngles.y - held.rest.y
        let short = turned - (turned / (2 * .pi)).rounded() * 2 * .pi
        settle(held, yawOffset: short, pitchOffset: held.node.eulerAngles.x - held.rest.x,
               velocity: speed, stiffness: 26)
    }
}
