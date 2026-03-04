import SwiftUI

struct ContentView: View {
    @EnvironmentObject var gameManager: GameManager

    var body: some View {
        ZStack {
            ARGameViewContainer()
                .environmentObject(gameManager)
                .ignoresSafeArea()

            // 차징 원형 게이지 오버레이
            if gameManager.isAiming && gameManager.phase == .playing {
                ChargingCircleView(
                    center: gameManager.aimStartPoint,
                    direction: gameManager.aimDirection,
                    power: gameManager.aimPower
                )
                .ignoresSafeArea()
                .allowsHitTesting(false)
            }

            VStack {
                topBar
                Spacer()
                bottomControls
            }
            .padding()

            if gameManager.phase == .lobby {
                lobbyOverlay
            }
        }
    }
    
    private var topBar: some View {
        VStack(spacing: 8) {
            HStack {
                Circle()
                    .fill(gameManager.isConnected ? Color.green : Color.red)
                    .frame(width: 10, height: 10)
                Text(gameManager.isConnected ? "연결됨: \(gameManager.peerName)" : "연결 대기중")
                    .font(.caption).foregroundColor(.white)
                Spacer()
                if gameManager.phase == .playing {
                    Text("내 점수: \(gameManager.myScore)")
                        .font(.caption.bold()).foregroundColor(.yellow)
                }
            }
            .padding(.horizontal, 12).padding(.vertical, 6)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12))
            
            if gameManager.phase == .playing || gameManager.phase == .castlePlaced {
                castleHPBar
            }
        }
        .padding(.top, 44)
    }
    
    private var castleHPBar: some View {
        VStack(spacing: 4) {
            Text("🏰 성 체력").font(.caption2).foregroundColor(.white)
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 6).fill(Color.gray.opacity(0.5))
                    RoundedRectangle(cornerRadius: 6)
                        .fill(gameManager.castleHPRatio > 0.5 ? .green : gameManager.castleHPRatio > 0.25 ? .orange : .red)
                        .frame(width: geo.size.width * gameManager.castleHPRatio)
                        .animation(.easeInOut(duration: 0.3), value: gameManager.castleHPRatio)
                }
            }
            .frame(height: 12)
            Text("\(gameManager.castleHP) / \(GameManager.maxCastleHP)")
                .font(.caption2.monospacedDigit()).foregroundColor(.white)
        }
        .padding(.horizontal, 12).padding(.vertical, 8)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12))
    }
    
    private var bottomControls: some View {
        VStack(spacing: 12) {
            if gameManager.phase == .connecting {
                Text("테이블 위 평면을 인식하면\n탭하여 성을 배치하세요")
                    .font(.callout).multilineTextAlignment(.center).foregroundColor(.white)
                    .padding()
                    .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12))
            }
            if gameManager.phase == .castlePlaced && (gameManager.isConnected || gameManager.isSoloMode) {
                Button { gameManager.startGame() } label: {
                    Label("게임 시작!", systemImage: "flag.checkered")
                        .font(.headline).foregroundColor(.white).padding()
                        .frame(maxWidth: .infinity)
                        .background(Color.blue, in: RoundedRectangle(cornerRadius: 16))
                }
            }
            if gameManager.phase == .playing {
                Text("화면을 스와이프하여 대포 발사! 💥")
                    .font(.callout.bold()).foregroundColor(.white).padding(8)
                    .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 10))
            }
            if gameManager.phase == .ended {
                endedOverlay
            }
        }
        .padding(.bottom, 20)
    }
    
    private var endedOverlay: some View {
        VStack(spacing: 12) {
            Text("🏆 성이 무너졌다!").font(.largeTitle.bold()).foregroundColor(.yellow)
            Text("내 점수: \(gameManager.myScore) | 상대 점수: \(gameManager.peerScore)")
                .font(.title3).foregroundColor(.white)
            Button { gameManager.resetGame() } label: {
                Label("다시 하기", systemImage: "arrow.counterclockwise")
                    .font(.headline).foregroundColor(.white).padding()
                    .background(Color.green, in: RoundedRectangle(cornerRadius: 16))
            }
        }
        .padding()
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 20))
    }
    
    private var lobbyOverlay: some View {
        VStack(spacing: 20) {
            Spacer()
            VStack(spacing: 16) {
                Image(systemName: "building.columns.fill")
                    .font(.system(size: 60)).foregroundColor(.orange)
                Text("Castle Crush").font(.largeTitle.bold()).foregroundColor(.white)
                Text("AR 멀티플레이어 성 파괴 게임")
                    .font(.subheadline).foregroundColor(.white.opacity(0.8))
                Divider().background(.white.opacity(0.3))
                
                Button { gameManager.startSoloMode() } label: {
                    HStack {
                        Image(systemName: "person.fill").font(.title2)
                        VStack(alignment: .leading) {
                            Text("솔로 연습").font(.callout.bold())
                            Text("혼자서 성 짓고 파괴하기").font(.caption2)
                        }
                        Spacer()
                        Image(systemName: "chevron.right")
                    }
                    .foregroundColor(.white).padding()
                    .background(Color.orange.opacity(0.85), in: RoundedRectangle(cornerRadius: 12))
                }

                Divider().background(.white.opacity(0.3))

                if !gameManager.isConnected {
                    HStack(spacing: 16) {
                        Button { gameManager.startHosting() } label: {
                            VStack {
                                Image(systemName: "antenna.radiowaves.left.and.right").font(.title2)
                                Text("방 만들기").font(.caption)
                            }
                            .foregroundColor(.white).frame(maxWidth: .infinity).padding()
                            .background(Color.blue.opacity(0.8), in: RoundedRectangle(cornerRadius: 12))
                        }
                        Button { gameManager.startJoining() } label: {
                            VStack {
                                Image(systemName: "magnifyingglass").font(.title2)
                                Text("방 찾기").font(.caption)
                            }
                            .foregroundColor(.white).frame(maxWidth: .infinity).padding()
                            .background(Color.purple.opacity(0.8), in: RoundedRectangle(cornerRadius: 12))
                        }
                    }
                    if gameManager.isSearching {
                        HStack {
                            ProgressView().tint(.white)
                            Text(gameManager.isHost ? "상대방 기다리는 중..." : "방 찾는 중...")
                                .font(.caption).foregroundColor(.white.opacity(0.8))
                        }
                    }
                } else {
                    Label("연결 완료! AR 화면으로 이동하세요", systemImage: "checkmark.circle.fill")
                        .foregroundColor(.green).font(.callout)
                    Button { gameManager.phase = .connecting } label: {
                        Text("AR 화면으로 →")
                            .font(.headline).foregroundColor(.white).padding()
                            .frame(maxWidth: .infinity)
                            .background(Color.green, in: RoundedRectangle(cornerRadius: 12))
                    }
                }
            }
            .padding(24)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 24))
            .padding(.horizontal, 20)
            Spacer()
        }
        .background(Color.black.opacity(0.4))
    }
}

// MARK: - 차징 원형 게이지
struct ChargingCircleView: View {
    let center: CGPoint
    let direction: CGPoint  // 정규화된 2D 스와이프 방향
    let power: Double       // 0~1

    private let ringRadius: CGFloat = 34
    private var ringColor: Color {
        Color(hue: (1.0 - power) * 0.33, saturation: 1.0, brightness: 1.0)
    }

    var body: some View {
        Canvas { ctx, _ in
            // ── 배경 원 (흰색 반투명) ──
            let bgRect = CGRect(x: center.x - ringRadius, y: center.y - ringRadius,
                                width: ringRadius * 2, height: ringRadius * 2)
            ctx.stroke(Path(ellipseIn: bgRect),
                       with: .color(.white.opacity(0.25)),
                       style: StrokeStyle(lineWidth: 5))

            // ── 차징 원호: 12시 방향부터 시계 방향으로 채워짐 ──
            if power > 0.01 {
                var arc = Path()
                arc.addArc(center: center,
                           radius: ringRadius,
                           startAngle: .degrees(-90),
                           endAngle: .degrees(-90 + 360 * power),
                           clockwise: false)
                ctx.stroke(arc, with: .color(ringColor),
                           style: StrokeStyle(lineWidth: 6, lineCap: .round))
            }

            // ── 방향 화살표 (스와이프가 8px 이상일 때만) ──
            let dirLen = hypot(direction.x, direction.y)
            guard dirLen > 0.1 else { return }
            let nx = direction.x / dirLen
            let ny = direction.y / dirLen

            // 화살표 시작: 링 바깥 6pt
            let arrowStart = CGPoint(x: center.x + nx * (ringRadius + 6),
                                     y: center.y + ny * (ringRadius + 6))
            // 화살표 길이: power에 따라 성장 (20~100pt)
            let arrowLen: CGFloat = 20 + CGFloat(power) * 80
            let arrowEnd = CGPoint(x: arrowStart.x + nx * arrowLen,
                                   y: arrowStart.y + ny * arrowLen)

            var shaft = Path()
            shaft.move(to: arrowStart)
            shaft.addLine(to: arrowEnd)
            ctx.stroke(shaft, with: .color(ringColor),
                       style: StrokeStyle(lineWidth: 4, lineCap: .round))

            // 화살표 머리
            let angle = atan2(ny, nx)
            let hs: CGFloat = 15
            var head = Path()
            head.move(to: arrowEnd)
            head.addLine(to: CGPoint(x: arrowEnd.x - hs * cos(angle - .pi / 5),
                                     y: arrowEnd.y - hs * sin(angle - .pi / 5)))
            head.addLine(to: CGPoint(x: arrowEnd.x - hs * cos(angle + .pi / 5),
                                     y: arrowEnd.y - hs * sin(angle + .pi / 5)))
            head.closeSubpath()
            ctx.fill(head, with: .color(ringColor))
        }
        // 파워 % 텍스트 (링 중앙)
        .overlay {
            if power > 0.05 {
                Text("\(Int(power * 100))%")
                    .font(.caption2.bold().monospacedDigit())
                    .foregroundColor(.white)
                    .position(center)
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }
}
