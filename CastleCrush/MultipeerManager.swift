import Foundation
import MultipeerConnectivity

class MultipeerManager: NSObject, ObservableObject {
    
    static let serviceType = "castle-crush"
    
    private let myPeerID: MCPeerID
    private var session: MCSession?
    private var advertiser: MCNearbyServiceAdvertiser?
    private var browser: MCNearbyServiceBrowser?
    
    @Published var isConnected = false
    @Published var connectedPeerName = ""
    @Published var isSearching = false
    
    var onReceive: ((GameMessage) -> Void)?
    
    override init() {
        let name = UIDevice.current.name
        self.myPeerID = MCPeerID(displayName: name)
        super.init()
    }
    
    private func makeSession() -> MCSession {
        let s = MCSession(peer: myPeerID, securityIdentity: nil, encryptionPreference: .none)
        s.delegate = self
        return s
    }
    
    func startHosting() {
        stopAll()
        let s = makeSession()
        self.session = s
        let adv = MCNearbyServiceAdvertiser(peer: myPeerID, discoveryInfo: nil, serviceType: Self.serviceType)
        adv.delegate = self
        adv.startAdvertisingPeer()
        self.advertiser = adv
        DispatchQueue.main.async { self.isSearching = true }
    }
    
    func startJoining() {
        stopAll()
        let s = makeSession()
        self.session = s
        let br = MCNearbyServiceBrowser(peer: myPeerID, serviceType: Self.serviceType)
        br.delegate = self
        br.startBrowsingForPeers()
        self.browser = br
        DispatchQueue.main.async { self.isSearching = true }
    }
    
    func send(_ message: GameMessage) {
        guard let session, !session.connectedPeers.isEmpty,
              let data = message.encoded else { return }
        try? session.send(data, toPeers: session.connectedPeers, with: .reliable)
    }
    
    func stopAll() {
        advertiser?.stopAdvertisingPeer()
        browser?.stopBrowsingForPeers()
        session?.disconnect()
        advertiser = nil
        browser = nil
        session = nil
        DispatchQueue.main.async {
            self.isSearching = false
            self.isConnected = false
            self.connectedPeerName = ""
        }
    }
}

extension MultipeerManager: MCSessionDelegate {
    func session(_ session: MCSession, peer peerID: MCPeerID, didChange state: MCSessionState) {
        DispatchQueue.main.async {
            switch state {
            case .connected:
                self.isConnected = true
                self.connectedPeerName = peerID.displayName
                self.isSearching = false
                self.advertiser?.stopAdvertisingPeer()
                self.browser?.stopBrowsingForPeers()
            case .notConnected:
                self.isConnected = session.connectedPeers.count > 0
                if !self.isConnected { self.connectedPeerName = "" }
            default: break
            }
        }
    }
    
    func session(_ session: MCSession, didReceive data: Data, fromPeer peerID: MCPeerID) {
        if let msg = GameMessage.decode(from: data) {
            DispatchQueue.main.async { self.onReceive?(msg) }
        }
    }
    
    func session(_ s: MCSession, didReceive stream: InputStream, withName n: String, fromPeer p: MCPeerID) {}
    func session(_ s: MCSession, didStartReceivingResourceWithName n: String, fromPeer p: MCPeerID, with pr: Progress) {}
    func session(_ s: MCSession, didFinishReceivingResourceWithName n: String, fromPeer p: MCPeerID, at u: URL?, withError e: Error?) {}
}

extension MultipeerManager: MCNearbyServiceAdvertiserDelegate {
    func advertiser(_ advertiser: MCNearbyServiceAdvertiser, didReceiveInvitationFromPeer peerID: MCPeerID,
                    withContext context: Data?, invitationHandler: @escaping (Bool, MCSession?) -> Void) {
        invitationHandler(true, session)
    }
}

extension MultipeerManager: MCNearbyServiceBrowserDelegate {
    func browser(_ browser: MCNearbyServiceBrowser, foundPeer peerID: MCPeerID, withDiscoveryInfo info: [String: String]?) {
        if let session { browser.invitePeer(peerID, to: session, withContext: nil, timeout: 10) }
    }
    func browser(_ browser: MCNearbyServiceBrowser, lostPeer peerID: MCPeerID) {}
}
