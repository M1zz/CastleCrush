import Foundation

/// 기기 간 동기화 메시지
enum GameMessage: Codable {
    case castlePlaced           // 상대방이 성을 배치함
    case startGame              // 게임 시작 신호
    case hit(damage: Int, shooterScore: Int)  // 포탄 적중
    case castleDestroyed        // 성 파괴 (동시 연출 트리거)
    case resetGame              // 재시작
    
    // Codable wrapper
    enum CodingKeys: String, CodingKey {
        case type, damage, shooterScore
    }
    
    enum MessageType: String, Codable {
        case castlePlaced, startGame, hit, castleDestroyed, resetGame
    }
    
    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        switch self {
        case .castlePlaced:
            try container.encode(MessageType.castlePlaced, forKey: .type)
        case .startGame:
            try container.encode(MessageType.startGame, forKey: .type)
        case .hit(let damage, let score):
            try container.encode(MessageType.hit, forKey: .type)
            try container.encode(damage, forKey: .damage)
            try container.encode(score, forKey: .shooterScore)
        case .castleDestroyed:
            try container.encode(MessageType.castleDestroyed, forKey: .type)
        case .resetGame:
            try container.encode(MessageType.resetGame, forKey: .type)
        }
    }
    
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let type = try container.decode(MessageType.self, forKey: .type)
        switch type {
        case .castlePlaced: self = .castlePlaced
        case .startGame: self = .startGame
        case .hit:
            let damage = try container.decode(Int.self, forKey: .damage)
            let score = try container.decode(Int.self, forKey: .shooterScore)
            self = .hit(damage: damage, shooterScore: score)
        case .castleDestroyed: self = .castleDestroyed
        case .resetGame: self = .resetGame
        }
    }
    
    var encoded: Data? {
        try? JSONEncoder().encode(self)
    }
    
    static func decode(from data: Data) -> GameMessage? {
        try? JSONDecoder().decode(GameMessage.self, from: data)
    }
}
