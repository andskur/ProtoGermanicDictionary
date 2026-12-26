#if os(iOS) || os(watchOS)
import Foundation
import WatchConnectivity

/// Local device-to-device saved-words sync between iPhone and Apple Watch using
/// WatchConnectivity. Never uses a server, never syncs drafts, and is a no-op
/// on devices where WatchConnectivity is unsupported (such as iPad).
@MainActor
public final class WatchSavedWordsSyncBridge {
    private static let payloadKey = "wurdaSavedWordsSyncV1"

    private weak var appState: AppState?
    private let delegateProxy = SessionDelegateProxy()
    private var isStarted = false

    public init(appState: AppState) {
        self.appState = appState
    }

    public func start() {
        guard !isStarted else { return }
        isStarted = true
        guard WCSession.isSupported() else { return }

        appState?.onSavedWordsSyncStateChanged = { [weak self] state in
            self?.push(state)
        }

        delegateProxy.onDidActivate = { [weak self] in
            Task { @MainActor in
                self?.handleActivation()
            }
        }
        delegateProxy.onWatchStateDidChange = { [weak self] in
            Task { @MainActor in
                self?.handleActivation()
            }
        }
        delegateProxy.onReceivePayload = { [weak self] data in
            Task { @MainActor in
                self?.handleIncomingPayload(data)
            }
        }

        let session = WCSession.default
        session.delegate = delegateProxy
        session.activate()
    }

    private func handleActivation() {
        guard WCSession.isSupported() else { return }
        let session = WCSession.default
        if let data = session.receivedApplicationContext[Self.payloadKey] as? Data {
            handleIncomingPayload(data)
        }
        guard canSend(on: session), let state = appState?.savedWordsSyncState, !state.isEmpty else {
            return
        }
        if let data = SavedWordsSyncEngine.encodePayload(state) {
            try? session.updateApplicationContext([Self.payloadKey: data])
        }
    }

    private func handleIncomingPayload(_ data: Data) {
        guard let remote = SavedWordsSyncEngine.decodePayload(data),
              let appState else {
            return
        }
        let merged = appState.applyRemoteSavedWordsSync(remote)
        if merged != remote {
            push(merged)
        }
    }

    private static let maxRealtimeMessageBytes = 60_000

    private func push(_ state: SavedWordsSyncState) {
        guard WCSession.isSupported() else { return }
        let session = WCSession.default
        guard canSend(on: session) else { return }
        guard let data = SavedWordsSyncEngine.encodePayload(state) else { return }
        pushApplicationContextAndBackground(data: data, on: session)

        if session.isReachable && data.count <= Self.maxRealtimeMessageBytes {
            session.sendMessage([Self.payloadKey: data], replyHandler: nil, errorHandler: nil)
        }
    }

    private func pushApplicationContextAndBackground(data: Data, on session: WCSession) {
        let dict: [String: Any] = [Self.payloadKey: data]
        do {
            try session.updateApplicationContext(dict)
        } catch {
            // Fall through to transferUserInfo so the latest snapshot is still queued.
        }
        for transfer in session.outstandingUserInfoTransfers where transfer.userInfo[Self.payloadKey] != nil {
            transfer.cancel()
        }
        session.transferUserInfo(dict)
    }

    private func canSend(on session: WCSession) -> Bool {
        guard session.activationState == .activated else { return false }
        #if os(iOS)
        return session.isPaired && session.isWatchAppInstalled
        #else
        return true
        #endif
    }
}

private final class SessionDelegateProxy: NSObject, WCSessionDelegate, @unchecked Sendable {
    var onDidActivate: (@Sendable () -> Void)?
    var onWatchStateDidChange: (@Sendable () -> Void)?
    var onReceivePayload: (@Sendable (Data) -> Void)?

    private static let payloadKey = "wurdaSavedWordsSyncV1"

    func session(
        _ session: WCSession,
        activationDidCompleteWith activationState: WCSessionActivationState,
        error: (any Error)?
    ) {
        if activationState == .activated {
            onDidActivate?()
        }
    }

    #if os(iOS)
    func sessionDidBecomeInactive(_ session: WCSession) {}

    func sessionDidDeactivate(_ session: WCSession) {
        session.activate()
    }

    func sessionWatchStateDidChange(_ session: WCSession) {
        if session.activationState == .activated {
            onWatchStateDidChange?()
        }
    }
    #endif

    func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
        if let data = applicationContext[Self.payloadKey] as? Data {
            onReceivePayload?(data)
        }
    }

    func session(_ session: WCSession, didReceiveUserInfo userInfo: [String: Any] = [:]) {
        if let data = userInfo[Self.payloadKey] as? Data {
            onReceivePayload?(data)
        }
    }

    func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
        if let data = message[Self.payloadKey] as? Data {
            onReceivePayload?(data)
        }
    }
}
#endif
