import AVFoundation
import CoreImage
import SwiftUI

final class Camera: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate {
    let session = AVCaptureSession()
    let device: AVCaptureDevice
    private let queue = DispatchQueue(label: "barcode.camera", qos: .userInitiated)
    private let context = CIContext()
    private var batch = CameraBatch()
    private var lastFrameTime: TimeInterval = 0
    private var finished = false
    private var interruption: NSObjectProtocol?
    var onResult: ((Result<Scan, Error>) -> Void)?

    init(device: AVCaptureDevice) {
        self.device = device
        super.init()
    }

    func start() {
        queue.async {
            do {
                guard self.device.isConnected else {
                    throw CameraError.unavailable
                }
                let input = try AVCaptureDeviceInput(device: self.device)
                let output = AVCaptureVideoDataOutput()
                output.alwaysDiscardsLateVideoFrames = true
                output.setSampleBufferDelegate(self, queue: self.queue)
                guard self.session.canAddInput(input), self.session.canAddOutput(output) else {
                    throw CameraError.unavailable
                }
                self.session.addInput(input)
                self.session.addOutput(output)
                self.interruption = NotificationCenter.default.addObserver(
                    forName: .AVCaptureSessionRuntimeError, object: self.session, queue: nil
                ) { [weak self] _ in
                    self?.queue.async { [weak self] in self?.fail(CameraError.unavailable) }
                }
                self.session.startRunning()
                if !self.session.isRunning { self.fail(CameraError.unavailable) }
            } catch {
                self.fail(error)
            }
        }
    }

    func stop() {
        queue.async {
            self.finished = true
            if let observer = self.interruption {
                NotificationCenter.default.removeObserver(observer)
                self.interruption = nil
            }
            self.session.stopRunning()
        }
    }

    private func fail(_ error: Error) {
        guard !finished else { return }
        finished = true
        DispatchQueue.main.async { self.onResult?(.failure(error)) }
    }

    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer,
                       from connection: AVCaptureConnection) {
        let now = ProcessInfo.processInfo.systemUptime
        guard !finished, now - lastFrameTime >= 0.2,
              let buffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        lastFrameTime = now
        do {
            if let scan = try Scanner.cameraFrame(buffer, context: context, batch: &batch) {
                DispatchQueue.main.async { self.onResult?(.success(scan)) }
            }
        } catch {
            fail(error)
        }
    }

    enum CameraError: Error { case unavailable }
}

struct CameraPreview: NSViewRepresentable {
    let session: AVCaptureSession

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        let layer = AVCaptureVideoPreviewLayer(session: session)
        layer.videoGravity = .resizeAspect
        view.layer = layer
        view.wantsLayer = true
        return view
    }

    func updateNSView(_ view: NSView, context: Context) {}
}
