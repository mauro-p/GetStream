import Foundation
@_implementationOnly import StreamVideo
@objc public enum IOSCallStatus: Int {
    case calling
    case reconnecting
    case connectionFailed
    case ended
}
@objc public class IOSUserInfo: NSObject {
    @objc public let name: String
    @objc public let photoUrl: String
    @objc public init(name: String, photoUrl: String) {
        self.name = name
        self.photoUrl = photoUrl
    }
}
@objc public protocol StreamIOSFacadeListener: AnyObject {
    @objc optional func onCallStatusChanged(_ status: IOSCallStatus)
    @objc optional func onDurationChanged(_ text: String)
    @objc optional func onRemoteUserChanged(_ user: IOSUserInfo)
    @objc optional func onMicEnabledChanged(_ enabled: Bool)
    @objc optional func onSpeakerEnabledChanged(_ enabled: Bool)
    @objc optional func onCallAccepted()
    @objc optional func onCallEnded()
    @objc optional func onParticipantJoined(remoteUserId: String, localUserId: String, isRemoteParticipant: Bool)
    @objc optional func onParticipantLeft(remoteUserId: String, localUserId: String, isRemoteParticipant: Bool)
    @objc optional func onCallRejected(timeout: Bool)
}
@objcMembers
public final class StreamIOSFacade: NSObject {
    public static let shared = StreamIOSFacade()
    private var client: StreamVideo?
    private var call: Call?
    private var listeners = NSHashTable<AnyObject>.weakObjects()
    private var disposables: [AnyObject] = []
    // MARK: - Listeners
    public func addListener(_ l: StreamIOSFacadeListener) { listeners.add(l) }
    public func removeListener(_ l: StreamIOSFacadeListener) { listeners.remove(l) }
    // MARK: - API
    public func initialize(userId: String,
                           token: String,
                           apiKey: String,
                           completion: @escaping (NSError?) -> Void) {
        if client != nil { completion(nil); return }
        let user = User(id: userId)
        let userToken = UserToken(rawValue: token)
        client = StreamVideo(apiKey: apiKey, user: user, token: userToken)
        completion(nil)
    }
    public func joinCall(callId: String,
                         callType: String,
                         completion: @escaping (NSError?) -> Void) {
        guard let client else { completion(err("Client nil")); return }
        let c = client.call(callType: callType, callId: callId)
        call = c
        Task {
            try? await c.microphone.enable()
            try? await c.speaker.disableSpeakerPhone()
            
            do {
                _ = try await c.join(create: false)
                self.wireUp(call: c)
                completion(nil)
            }catch{
                completion(error as NSError)
            }
        }
    }
    public func acceptCall(callId: String,
                           callType: String,
                           completion: @escaping (NSError?) -> Void) {
        guard let client else { completion(err("Client nil")); return }
        let c = client.call(callType: callType, callId: callId)
        call = c
        Task {
            try? await c.microphone.enable()
            try? await c.speaker.disableSpeakerPhone()
            
            do {
                _ = try await c.accept()
                self.wireUp(call: c)
                completion(nil)
            }catch{
                completion(error as NSError)
            }
        }
    }
    public func fetchCall(callId: String,
                          callType: String,
                          completion: @escaping (IOSUserInfo?, NSError?) -> Void) {
        guard let client else { completion(nil, err("Client nil")); return }
        let c = client.call(callType: callType, callId: callId)
        
        Task {
            do {
                let response = try await c.get()
                let creator = response.call.createdBy
                let info = IOSUserInfo(
                    name: creator.name ?? "",
                    photoUrl: creator.image ?? ""
                )
                completion(info, nil)
            }catch{
                completion(nil, error as NSError)
            }
        }
    }
    public func leaveCall(completion: ((NSError?) -> Void)? = nil) {
        guard let c = call else { completion?(nil); return }
        c.leave()
        self.teardown()
        completion?(nil)
    }
    public func rejectCall(completion: ((NSError?) -> Void)? = nil) {
        guard let c = call else { completion?(nil); return }
        
        Task {
            do {
                try await c.reject(reason: "reject_by_local_user")
                self.teardown()
                completion?(nil)
            }catch{
                completion?(error as NSError)
            }
        }
    }
    public func toggleMic(completion: @escaping (Bool, NSError?) -> Void) {
        guard let c = call else { completion(false, err("Call nil")); return }
        Task {
            do {
                try await c.microphone.toggle()
                let enabled = (c.microphone.status == .enabled)
                completion(enabled, nil)
            } catch {
                let enabled = (c.microphone.status == .enabled)
                completion(enabled, error as NSError)
            }
        }
    }
    public func toggleSpeaker(completion: @escaping (Bool, NSError?) -> Void) {
        guard let c = call else { completion(false, err("Call nil")); return }
        Task {
            do {
                try await c.speaker.toggleSpeakerPhone()
                let enabled = (c.speaker.status == .enabled)
                completion(enabled, nil)
            } catch {
                let enabled = (c.speaker.status == .enabled)
                completion(enabled, error as NSError)
            }
        }
    }
    @MainActor
    public func currentDurationText() -> String {
        guard let c = call else { return "0min 00seg" }
        let seconds = c.state.duration
        return formatDuration(seconds: seconds)
    }
    // MARK: - Internals
    private func wireUp(call: Call) {
        teardown()
        // Observers de estado/duración/usuarios/mic/speaker/eventos…
        // (igual que antes, no cambia salvo que uses call.microphone/speaker en publishers)
    }
    private func teardown() {
        disposables.removeAll()
        call = nil
    }
    private func emit(_ block: (StreamIOSFacadeListener) -> Void) {
        for obj in listeners.allObjects {
            (obj as? StreamIOSFacadeListener).map(block)
        }
    }
    private func err(_ msg: String, code: Int = 1) -> NSError {
        NSError(domain: "StreamIOSFacade", code: code, userInfo: [NSLocalizedDescriptionKey: msg])
    }
    private func formatDuration(seconds: TimeInterval) -> String {
        let s = Int(seconds)
        let m = s / 60, r = s % 60
        return "\(m)min \(String(format: "%02d", r))seg"
    }
}
