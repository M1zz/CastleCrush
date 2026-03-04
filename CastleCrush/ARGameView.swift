import SwiftUI
import RealityKit
import ARKit

struct ARGameViewContainer: UIViewRepresentable {
    @EnvironmentObject var gameManager: GameManager
    
    func makeCoordinator() -> Coordinator {
        Coordinator(gameManager: gameManager)
    }
    
    func makeUIView(context: Context) -> ARView {
        let arView = ARView(frame: .zero)
        
        let config = ARWorldTrackingConfiguration()
        config.planeDetection = [.horizontal]
        config.environmentTexturing = .automatic
        arView.session.run(config)
        
        let coaching = ARCoachingOverlayView()
        coaching.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        coaching.session = arView.session
        coaching.goal = .horizontalPlane
        arView.addSubview(coaching)
        
        let tap = UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handleTap(_:)))
        arView.addGestureRecognizer(tap)

        let pan = UIPanGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handleSwipe(_:)))
        pan.minimumNumberOfTouches = 1
        pan.maximumNumberOfTouches = 1
        arView.addGestureRecognizer(pan)
        
        context.coordinator.arView = arView
        context.coordinator.setupCallbacks()
        
        return arView
    }
    
    func updateUIView(_ uiView: ARView, context: Context) {}
    
    class Coordinator: NSObject {
        let gameManager: GameManager
        var arView: ARView?
        var castleAnchor: AnchorEntity?
        var castleEntity: Entity?
        var swipeStartLocation: CGPoint = .zero
        var pressStartTime: Date = Date()
        var powerTimer: Timer?
        let maxPressTime: Double = 2.0
        
        init(gameManager: GameManager) {
            self.gameManager = gameManager
            super.init()
        }
        
        func setupCallbacks() {
            gameManager.onCastleDestroyed = { [weak self] in
                self?.handleDestruction()
            }
            gameManager.onCastleHit = { [weak self] damage in
                self?.handleHitEffect(damage: damage)
            }
            gameManager.onResetCastle = { [weak self] in
                self?.resetCastle()
            }
        }
        
        @objc func handleTap(_ recognizer: UITapGestureRecognizer) {
            guard let arView else { return }
            let location = recognizer.location(in: arView)
            if gameManager.phase == .connecting {
                placeCastle(at: location, in: arView)
            }
        }

        @objc func handleSwipe(_ recognizer: UIPanGestureRecognizer) {
            guard let arView else { return }
            guard gameManager.phase == .playing || gameManager.phase == .castlePlaced else { return }

            switch recognizer.state {
            case .began:
                swipeStartLocation = recognizer.location(in: arView)
                pressStartTime = Date()
                gameManager.isAiming = true
                gameManager.aimStartPoint = swipeStartLocation
                gameManager.aimDirection = .zero  // 스와이프 전엔 화살표 없음
                gameManager.aimPower = 0
                startPowerTimer()

            case .changed:
                let translation = recognizer.translation(in: arView)
                let len = hypot(translation.x, translation.y)
                if len > 8 {
                    gameManager.aimDirection = CGPoint(x: translation.x / len, y: translation.y / len)
                }

            case .ended, .cancelled:
                let translation = recognizer.translation(in: arView)
                let len = hypot(translation.x, translation.y)
                let power = Float(min(Date().timeIntervalSince(pressStartTime) / maxPressTime, 1.0))
                stopPowerTimer()
                gameManager.isAiming = false

                if power > 0.03 {
                    // 스와이프 없으면 .zero → 직선 정면 발사
                    let dir = len > 12
                        ? CGPoint(x: translation.x / len, y: translation.y / len)
                        : .zero
                    shootWithChargedPower(startLocation: swipeStartLocation, swipeDirection: dir, power: power, in: arView)
                }

            default:
                break
            }
        }

        func startPowerTimer() {
            powerTimer?.invalidate()
            powerTimer = Timer.scheduledTimer(withTimeInterval: 1.0 / 30.0, repeats: true) { [weak self] _ in
                guard let self else { return }
                let elapsed = Date().timeIntervalSince(self.pressStartTime)
                self.gameManager.aimPower = min(elapsed / self.maxPressTime, 1.0)
            }
        }

        func stopPowerTimer() {
            powerTimer?.invalidate()
            powerTimer = nil
        }
        
        func placeCastle(at point: CGPoint, in arView: ARView) {
            let results = arView.raycast(from: point, allowing: .estimatedPlane, alignment: .horizontal)
            guard let first = results.first else { return }
            
            castleAnchor?.removeFromParent()
            
            let anchor = AnchorEntity(world: first.worldTransform)
            let castle = CastleBuilder.buildCastle()
            anchor.addChild(castle)
            
            let ground = ModelEntity(
                mesh: .generatePlane(width: 2, depth: 2),
                materials: [OcclusionMaterial()]
            )
            ground.collision = CollisionComponent(shapes: [.generateBox(width: 2, height: 0.001, depth: 2)])
            var groundPhysics = PhysicsBodyComponent()
            groundPhysics.mode = .static
            ground.components.set(groundPhysics)
            anchor.addChild(ground)
            
            arView.scene.addAnchor(anchor)
            
            self.castleAnchor = anchor
            self.castleEntity = castle
            
            let generator = UIImpactFeedbackGenerator(style: .heavy)
            generator.impactOccurred()
            
            DispatchQueue.main.async {
                self.gameManager.castleDidPlace()
            }
        }
        
        func shootWithChargedPower(startLocation: CGPoint, swipeDirection: CGPoint, power: Float, in arView: ARView) {
            guard let cameraTransform = arView.session.currentFrame?.camera.transform else { return }

            let camPos  = SIMD3<Float>(cameraTransform.columns.3.x, cameraTransform.columns.3.y, cameraTransform.columns.3.z)
            let right   = SIMD3<Float>(cameraTransform.columns.0.x, cameraTransform.columns.0.y, cameraTransform.columns.0.z)
            let forward = SIMD3<Float>(-cameraTransform.columns.2.x, -cameraTransform.columns.2.y, -cameraTransform.columns.2.z)

            let spawnPos = camPos + forward * 0.15

            // 성이 있으면 성 방향, 없으면 카메라 정면
            let baseDir: SIMD3<Float>
            if let cAnchor = castleAnchor {
                let castleCenter = cAnchor.convert(position: SIMD3<Float>(0, 0.08, 0), to: nil)
                baseDir = normalize(normalize(castleCenter - spawnPos) + SIMD3<Float>(0, 0.28, 0))
            } else {
                baseDir = normalize(forward + SIMD3<Float>(0, 0.28, 0))
            }

            let isSwipe = abs(swipeDirection.x) > 0.01 || abs(swipeDirection.y) > 0.01
            let finalDir: SIMD3<Float>
            if isSwipe {
                // 스와이프 방향이 곧 발사 방향 (성 방향 무시)
                let dx = Float(swipeDirection.x)
                let dy = Float(swipeDirection.y)   // +1 = 화면 아래, -1 = 화면 위
                let horizRight   = normalize(SIMD3<Float>(right.x,   0, right.z))
                let horizForward = normalize(SIMD3<Float>(forward.x, 0, forward.z))
                // 화면 위로 스와이프 → 전방, 좌우 스와이프 → 좌우, 항상 위로 보정해 포물선
                finalDir = normalize(
                    horizForward * max(-dy, 0.15) +
                    horizRight   * dx +
                    SIMD3<Float>(0, 0.28, 0)
                )
            } else {
                // 스와이프 없으면 성(또는 정면) 방향으로 직선 포물선
                finalDir = baseDir
            }

            let speed = power * 3.0 + 2.0

            let ballSize: Float = 0.022
            let ball = ModelEntity(
                mesh: .generateSphere(radius: ballSize),
                materials: [SimpleMaterial(color: .orange, isMetallic: true)]
            )
            ball.name = "projectile"
            ball.collision = CollisionComponent(shapes: [.generateSphere(radius: ballSize)])

            var ballPhysics = PhysicsBodyComponent()
            ballPhysics.mode = .dynamic
            ballPhysics.massProperties.mass = 0.5
            ball.components.set(ballPhysics)

            var motion = PhysicsMotionComponent()
            motion.linearVelocity = finalDir * speed
            ball.components.set(motion)

            let ballAnchor = AnchorEntity(world: spawnPos)
            ballAnchor.addChild(ball)
            arView.scene.addAnchor(ballAnchor)

            let style: UIImpactFeedbackGenerator.FeedbackStyle = power > 0.7 ? .heavy : power > 0.4 ? .medium : .light
            UIImpactFeedbackGenerator(style: style).impactOccurred()

            // 성이 있을 때만 히트 체크
            if let castle = castleEntity, let cAnchor = castleAnchor {
                for delay in [0.3, 0.6, 1.0, 1.5, 2.0] {
                    DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
                        self?.checkProjectileHit(ball: ball, castle: castle, castleAnchor: cAnchor)
                    }
                }
            }

            DispatchQueue.main.asyncAfter(deadline: .now() + 3.5) {
                arView.scene.removeAnchor(ballAnchor)
            }
        }

        func checkProjectileHit(ball: ModelEntity, castle: Entity, castleAnchor: AnchorEntity) {
            // 월드 좌표로 거리 비교
            let ballWorldPos = ball.convert(position: .zero, to: nil)
            var minDist: Float = .infinity

            for child in castle.children {
                let blockWorldPos = child.convert(position: .zero, to: nil)
                let dist = distance(blockWorldPos, ballWorldPos)
                minDist = min(minDist, dist)
            }

            if minDist < 0.12 {
                let damage = Int.random(in: 5...15)
                // 히트 위치를 castleAnchor 로컬 좌표로 변환 후 물리 효과
                let hitLocal = castleAnchor.convert(position: ballWorldPos, from: nil)
                CastleBuilder.activatePhysicsNearby(castle: castle, hitPosition: hitLocal)
                UIImpactFeedbackGenerator(style: .heavy).impactOccurred()
                DispatchQueue.main.async {
                    self.gameManager.applyLocalHit(damage: damage)
                }
            }
        }
        
        func handleDestruction() {
            guard let castle = castleEntity else { return }
            CastleBuilder.destroyAll(castle: castle)
            let generator = UINotificationFeedbackGenerator()
            generator.notificationOccurred(.success)
        }
        
        func handleHitEffect(damage: Int) {
            guard let castle = castleEntity else { return }
            let randomPos = SIMD3<Float>(
                Float.random(in: -0.05...0.05),
                Float.random(in: 0.02...0.08),
                Float.random(in: -0.05...0.05)
            )
            CastleBuilder.activatePhysicsNearby(castle: castle, hitPosition: randomPos, radius: 0.05)
        }
        
        func resetCastle() {
            castleAnchor?.removeFromParent()
            castleEntity = nil
            castleAnchor = nil
        }
    }
}
