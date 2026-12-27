import AVFoundation
import SwiftUI
import UniformTypeIdentifiers

struct CameraChoice: Codable, Equatable {
    let id: String
    let name: String
    let phone: Bool

    init(_ device: AVCaptureDevice) {
        id = device.uniqueID
        name = device.localizedName
        phone = device.isContinuityCamera
    }

    var title: String {
        phone && !name.localizedCaseInsensitiveContains("iPhone") ? "iPhone · " + name : name
    }
}

@MainActor
final class Model: ObservableObject {
    enum State {
        case idle, loading, permission, live(Camera), result(Scan), error(String)
    }

    @Published private(set) var state = State.idle
    @Published private(set) var devices: [AVCaptureDevice] = []
    @Published private(set) var selected: CameraChoice?
    @Published private(set) var liveResults: Scan?
    @Published var automatic: Bool {
        didSet {
            defaults.set(automatic, forKey: "automaticFinish")
            scheduleFinish()
        }
    }
    private let discovery = AVCaptureDevice.DiscoverySession(
        deviceTypes: [.builtInWideAngleCamera, .continuityCamera, .external],
        mediaType: .video, position: .unspecified
    )
    private var observation: NSKeyValueObservation?
    private let defaults: UserDefaults
    private let preference = "selectedCamera"
    private var operation = UUID()
    private var finishTask: Task<Void, Never>?

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        automatic = defaults.bool(forKey: "automaticFinish")
        if let data = defaults.data(forKey: preference) {
            selected = try? JSONDecoder().decode(CameraChoice.self, from: data)
        }
        refreshDevices()
        observation = discovery.observe(\.devices) { [weak self] _, _ in
            DispatchQueue.main.async { self?.refreshDevices() }
        }
    }

    var currentDevice: AVCaptureDevice? {
        if let selected {
            return devices.first { $0.uniqueID == selected.id }
        }
        return devices.first { $0.deviceType == .builtInWideAngleCamera } ?? devices.first
    }

    var cameraTitle: String {
        if let device = currentDevice { return CameraChoice(device).title }
        return selected?.title ?? String(localized: "Choose Camera")
    }

    var scanning: Bool {
        switch state {
        case .permission, .live: return true
        default: return false
        }
    }

    var scanButtonTitle: String {
        if liveResults != nil { return String(localized: "Finish Scan") }
        return scanning ? String(localized: "Stop Scan") : String(localized: "Start Scan")
    }

    func toggleScan() {
        if scanning { complete() } else { start() }
    }

    func refreshDevices() {
        devices = discovery.devices
        if case .live(let camera) = state, !devices.contains(where: { $0.uniqueID == camera.device.uniqueID }) {
            complete(error: String(localized: "Camera disconnected. Reconnect it or select another camera."))
        }
    }

    func choose(_ choice: CameraChoice) {
        if scanning { complete() }
        selected = choice
        defaults.set(try? JSONEncoder().encode(choice), forKey: preference)
        if case .error = state { state = .idle }
    }

    func stop() {
        operation = UUID()
        finishTask?.cancel()
        finishTask = nil
        if case .live(let camera) = state { camera.stop() }
        liveResults = nil
        state = .idle
    }

    func complete(error: String? = nil) {
        let results = liveResults
        stop()
        if let results {
            state = .result(results)
        } else if let error {
            state = .error(error)
        }
    }

    private func scheduleFinish() {
        finishTask?.cancel()
        guard automatic, liveResults != nil else { return }
        finishTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(2))
            guard !Task.isCancelled else { return }
            self?.complete()
        }
    }

    func receive(_ scan: Scan) {
        let countChanged = scan.allCodes.count != liveResults?.allCodes.count
        liveResults = scan
        if countChanged { scheduleFinish() }
    }

    func start() {
        stop()
        refreshDevices()
        guard let device = currentDevice else {
            state = .error(selected?.phone == true
                ? String(localized: "Lock your iPhone and keep it near your Mac, or connect it over USB. You can also select another camera.")
                : String(localized: "Connect a camera or select another one from the menu."))
            return
        }
        let token = operation
        state = .permission
        Task {
            let allowed = await AVCaptureDevice.requestAccess(for: .video)
            guard operation == token else { return }
            guard allowed else {
                state = .error(String(localized: "Allow BarScan to use the camera in System Settings → Privacy & Security → Camera."))
                return
            }
            guard device.isConnected else {
                state = .error(String(localized: "Camera disconnected. Reconnect it and try again."))
                return
            }
            let camera = Camera(device: device)
            camera.onResult = { [weak self] result in
                guard let self, self.operation == token else { return }
                switch result {
                case .success(let scan): self.receive(scan)
                case .failure: self.complete(error: String(localized: "Unable to read the camera feed. Check the connection and try again."))
                }
            }
            state = .live(camera)
            camera.start()
        }
    }

    func open() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.image]
        panel.allowsMultipleSelection = false
        if panel.runModal() == .OK, let url = panel.url { scan(url) }
    }

    func scan(_ url: URL) {
        scan { try Data(contentsOf: url, options: .mappedIfSafe) }
    }

    func scan(_ load: @escaping () throws -> Data) {
        stop()
        state = .loading
        let token = operation
        Task {
            let result = await Task.detached(priority: .userInitiated) {
                Result { try Scanner.image(load()) }
            }.value
            guard token == operation else { return }
            switch result {
            case .success(let scan): state = .result(scan)
            case .failure: state = .error(String(localized: "Unable to read the image. Try a PNG, JPEG or HEIC file."))
            }
        }
    }

    func paste() {
        let board = NSPasteboard.general
        if let url = NSURL(from: board) as URL?, url.isFileURL {
            scan(url)
        } else if let data = board.data(forType: .png) ?? board.data(forType: .tiff) {
            scan { data }
        } else {
            stop()
            state = .error(String(localized: "The clipboard is empty or contains no image. Copy an image or screenshot and try again."))
        }
    }

    func drop(_ providers: [NSItemProvider]) -> Bool {
        guard let provider = providers.first else { return false }
        let isFile = provider.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier)
        let type = isFile ? UTType.fileURL : UTType.image
        stop()
        state = .loading
        let token = operation
        provider.loadDataRepresentation(forTypeIdentifier: type.identifier) { [weak self] data, _ in
            DispatchQueue.main.async {
                guard let self, self.operation == token else { return }
                guard let data else {
                    self.state = .error(String(localized: "Unable to read the dropped image."))
                    return
                }
                if isFile, let url = URL(dataRepresentation: data, relativeTo: nil), url.isFileURL {
                    self.scan(url)
                } else {
                    self.scan { data }
                }
            }
        }
        return true
    }
}
