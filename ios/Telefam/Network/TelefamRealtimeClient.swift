import Foundation

final class TelefamRealtimeClientIOS {
    private var task: URLSessionWebSocketTask?
    private let session: URLSession
    private var pingTimer: Timer?
    private var reconnectWorkItem: DispatchWorkItem?
    private var currentURL: URL?
    private var manuallyClosed = false

    var onEvent: ((String, [String: Any]) -> Void)?
    var onConnectionChange: ((Bool) -> Void)?

    init() {
        let cfg = URLSessionConfiguration.default
        cfg.waitsForConnectivity = true
        self.session = URLSession(configuration: cfg)
    }

    func connect(url: URL) {
        if currentURL == url && task != nil && !manuallyClosed { return }
        disconnect()
        manuallyClosed = false
        currentURL = url

        let wsTask = session.webSocketTask(with: url)
        self.task = wsTask
        wsTask.resume()
        DispatchQueue.main.async { [weak self] in
            self?.onConnectionChange?(true)
        }
        startPing()
        receiveLoop(wsTask)
    }

    func disconnect() {
        manuallyClosed = true
        reconnectWorkItem?.cancel()
        pingTimer?.invalidate()
        pingTimer = nil
        task?.cancel(with: .goingAway, reason: nil)
        task = nil
        DispatchQueue.main.async { [weak self] in
            self?.onConnectionChange?(false)
        }
    }

    func sendJSON(_ dict: [String: Any]) {
        guard let task, let data = try? JSONSerialization.data(withJSONObject: dict),
              let text = String(data: data, encoding: .utf8) else { return }
        task.send(.string(text)) { _ in }
    }

    private func startPing() {
        pingTimer?.invalidate()
        pingTimer = Timer.scheduledTimer(withTimeInterval: 25, repeats: true) { [weak self] _ in
            self?.task?.sendPing { err in
                if err != nil {
                    self?.scheduleReconnect()
                }
            }
        }
    }

    private func receiveLoop(_ wsTask: URLSessionWebSocketTask) {
        wsTask.receive { [weak self] result in
            guard let self else { return }
            switch result {
            case .failure:
                DispatchQueue.main.async {
                    self.onConnectionChange?(false)
                    self.scheduleReconnect()
                }
            case .success(let message):
                var rawData: Data?
                switch message {
                case .string(let s): rawData = s.data(using: .utf8)
                case .data(let d): rawData = d
                @unknown default: break
                }
                if let rawData,
                   let obj = try? JSONSerialization.jsonObject(with: rawData) as? [String: Any],
                   let evType = obj["type"] as? String {
                    let dataDict = (obj["data"] as? [String: Any])
                        ?? (obj["payload"] as? [String: Any])
                        ?? obj
                    DispatchQueue.main.async {
                        self.onEvent?(evType, dataDict)
                    }
                }
                if !self.manuallyClosed && self.task === wsTask {
                    self.receiveLoop(wsTask)
                }
            }
        }
    }

    private func scheduleReconnect() {
        guard !manuallyClosed, let url = currentURL else { return }
        reconnectWorkItem?.cancel()
        let work = DispatchWorkItem { [weak self] in
            guard let self, !self.manuallyClosed else { return }
            self.task = nil
            self.connect(url: url)
        }
        reconnectWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 3.5, execute: work)
    }
}
