import Foundation
import Combine

enum GamePhase {
    case lobby
    case connecting     // AR 화면, 성 배치 전
    case castlePlaced   // 성 배치 완료, 게임 시작 대기
    case playing        // 게임 진행중
    case ended          // 성 파괴됨
}

class GameManager: ObservableObject {

    static let maxCastleHP = 100

    @Published var phase: GamePhase = .lobby
    @Published var castleHP: Int = maxCastleHP
    @Published var myScore: Int = 0
    @Published var peerScore: Int = 0
    @Published var isHost = false
    @Published var isSoloMode = false

    // 조준 상태 (화살표 오버레이용)
    @Published var isAiming: Bool = false
    @Published var aimStartPoint: CGPoint = .zero
    @Published var aimDirection: CGPoint = CGPoint(x: 0, y: -1)  // 정규화된 방향
    @Published var aimPower: Double = 0  // 0~1

    let multipeer = MultipeerManager()
    
    // AR View에서 세팅
    var onCastleDestroyed: (() -> Void)?
    var onCastleHit: ((Int) -> Void)?  // damage amount
    var onResetCastle: (() -> Void)?
    
    var isConnected: Bool { multipeer.isConnected }
    var peerName: String { multipeer.connectedPeerName }
    var isSearching: Bool { multipeer.isSearching }
    var castleHPRatio: CGFloat { CGFloat(max(0, castleHP)) / CGFloat(Self.maxCastleHP) }
    
    init() {
        multipeer.onReceive = { [weak self] msg in
            self?.handleReceived(msg)
        }
    }
    
    // MARK: - Lobby Actions
    func startHosting() {
        isSoloMode = false
        isHost = true
        multipeer.startHosting()
    }

    func startJoining() {
        isSoloMode = false
        isHost = false
        multipeer.startJoining()
    }

    func startSoloMode() {
        isSoloMode = true
        phase = .connecting
    }
    
    // MARK: - Game Flow
    func castleDidPlace() {
        phase = .castlePlaced
        if !isSoloMode { multipeer.send(.castlePlaced) }
    }

    func startGame() {
        phase = .playing
        if !isSoloMode { multipeer.send(.startGame) }
    }

    func applyLocalHit(damage: Int) {
        guard phase == .playing else { return }
        myScore += damage
        castleHP -= damage
        onCastleHit?(damage)
        if !isSoloMode { multipeer.send(.hit(damage: damage, shooterScore: myScore)) }
        checkDestroyed()
    }

    func resetGame() {
        castleHP = Self.maxCastleHP
        myScore = 0
        peerScore = 0
        phase = .connecting
        onResetCastle?()
        if !isSoloMode { multipeer.send(.resetGame) }
    }
    
    // MARK: - Receive Handler
    private func handleReceived(_ msg: GameMessage) {
        switch msg {
        case .castlePlaced:
            // 상대도 성 배치 완료
            break
            
        case .startGame:
            phase = .playing
            
        case .hit(let damage, let shooterScore):
            castleHP -= damage
            peerScore = shooterScore
            onCastleHit?(damage)
            checkDestroyed()
            
        case .castleDestroyed:
            triggerDestruction()
            
        case .resetGame:
            castleHP = Self.maxCastleHP
            myScore = 0
            peerScore = 0
            phase = .connecting
            onResetCastle?()
        }
    }
    
    private func checkDestroyed() {
        if castleHP <= 0 {
            castleHP = 0
            multipeer.send(.castleDestroyed)
            triggerDestruction()
        }
    }
    
    private func triggerDestruction() {
        phase = .ended
        onCastleDestroyed?()
    }
}
