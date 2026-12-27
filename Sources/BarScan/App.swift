import SwiftUI
import AVFoundation
import UniformTypeIdentifiers

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
}

@main
struct BarcodeApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var delegate
    @StateObject private var model = Model()

    var body: some Scene {
        Window("BarScan", id: "scanner") {
            ContentView(model: model)
                .frame(minWidth: 680, minHeight: 420)
                .onOpenURL { model.scan($0) }
                .onDisappear { model.stop() }
        }
        .defaultSize(width: 840, height: 520)
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("Open Image…") { model.open() }.keyboardShortcut("o")
            }
            CommandGroup(replacing: .pasteboard) {
                Button("Paste Image") { model.paste() }.keyboardShortcut("v")
            }
            CommandMenu("Scan") {
                Button(model.scanButtonTitle) { model.toggleScan() }
                    .keyboardShortcut(.return, modifiers: .command)
                Toggle("Auto-finish", isOn: $model.automatic)
            }
        }
    }
}

struct ContentView: View {
    @ObservedObject var model: Model
    @State private var dropping = false
    @Environment(\.colorScheme) private var scheme
    private let accent = Color(red: 0.02, green: 0.49, blue: 0.39)
    private var ink: Color { scheme == .dark ? Color(red: 0.37, green: 0.88, blue: 0.74) : accent }

    var body: some View {
        VStack(spacing: 18) {
            controls
            content
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 16))
                .overlay {
                    if dropping {
                        RoundedRectangle(cornerRadius: 16).stroke(accent, lineWidth: 3)
                    }
                }
            HStack {
                Toggle("Auto-finish", isOn: $model.automatic)
                if model.automatic {
                    Text("Finish after 2 seconds without a new code").foregroundStyle(.secondary)
                } else {
                    Text("Scan continuously. Press ⌘Return to finish.").foregroundStyle(.secondary)
                }
                Spacer()
            }.font(.callout)
        }
        .padding(22)
        .tint(accent)
        .onDrop(of: [.fileURL, .image], isTargeted: $dropping, perform: model.drop)
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.willHideNotification)) { _ in
            if model.scanning { model.complete() }
        }
    }

    private var controls: some View {
        HStack(spacing: 10) {
            Button { model.open() } label: { Label("Open Image", systemImage: "photo") }
            Button { model.paste() } label: { Label("Paste", systemImage: "doc.on.clipboard") }
            Spacer(minLength: 10)
            Menu {
                ForEach(model.devices, id: \.uniqueID) { device in
                    Button { model.choose(CameraChoice(device)) } label: {
                        Label(CameraChoice(device).title, systemImage: device.uniqueID == model.currentDevice?.uniqueID
                              ? "checkmark" : (device.isContinuityCamera ? "iphone" : "video"))
                    }
                }
                if model.devices.isEmpty {
                    Text("No cameras found")
                }
                Divider()
                Button("Refresh Camera List") { model.refreshDevices() }
            } label: {
                Label(model.cameraTitle, systemImage: model.selected?.phone == true ||
                      model.currentDevice?.isContinuityCamera == true ? "iphone" : "video")
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .frame(maxWidth: 240)
            }
            .fixedSize(horizontal: true, vertical: false)
            .help("BarScan remembers the camera you choose.")
            Button { model.toggleScan() } label: {
                Label(model.scanButtonTitle,
                      systemImage: model.liveResults != nil ? "checkmark" : (model.scanning ? "stop.fill" : "viewfinder"))
            }
            .buttonStyle(.borderedProminent)
        }
        .controlSize(.large)
    }

    @ViewBuilder private var content: some View {
        switch model.state {
        case .idle:
            VStack(spacing: 14) {
                Image(systemName: "barcode.viewfinder")
                    .font(.system(size: 82, weight: .light))
                    .foregroundStyle(ink)
                    .padding(.bottom, 10)
                Text(dropping ? "Release to scan" : "Drop an image here")
                    .font(.title2.weight(.semibold))
                Text("Paste a screenshot with ⌘V or scan with a camera.")
                    .foregroundStyle(.secondary)
                if model.selected != nil && model.currentDevice == nil {
                    Text("The last camera you selected is offline.").foregroundStyle(.secondary)
                }
            }
        case .loading, .permission:
            ProgressView(model.scanning ? "Opening camera…" : "Reading image…")
        case .live(let camera):
            HStack(spacing: 20) {
                CameraPreview(session: camera.session)
                    .background(.black)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                if let scan = model.liveResults {
                    CodeList(scan: scan, ink: ink, live: true)
                } else {
                    VStack(alignment: .leading, spacing: 14) {
                        Text("Scanning").font(.title3.bold())
                        Text("Point the camera at a barcode or QR code.").foregroundStyle(.secondary)
                        Spacer()
                    }.frame(width: 260, alignment: .leading)
                }
            }.padding(20)
        case .result(let scan):
            ResultView(scan: scan, accent: accent, ink: ink)
        case .error(let message):
            VStack(spacing: 16) {
                Image(systemName: "exclamationmark.circle")
                    .font(.system(size: 40))
                    .foregroundStyle(.secondary)
                Text(message).font(.title3).multilineTextAlignment(.center)
                Button("Back") { model.stop() }
            }.padding(32)
        }
    }
}

struct ResultView: View {
    let scan: Scan
    let accent: Color
    let ink: Color

    var body: some View {
        HStack(spacing: 20) {
            Image(decorative: scan.image, scale: 1)
                .resizable()
                .scaledToFit()
                .overlay {
                    GeometryReader { geometry in
                        ForEach(Array(scan.codes.enumerated()), id: \.element.id) { index, code in
                            let box = code.bounds
                            let size = geometry.size
                            Rectangle()
                                .stroke(accent, lineWidth: 2)
                                .frame(width: size.width * box.width, height: size.height * box.height)
                                .overlay(alignment: .topLeading) {
                                    Text(String(index + 1))
                                        .font(.caption.bold())
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 3)
                                        .background(accent, in: RoundedRectangle(cornerRadius: 4))
                                        .foregroundStyle(.white)
                                        .offset(y: -20)
                                }
                                .position(x: size.width * box.midX, y: size.height * box.midY)
                        }
                    }
                }
                .padding(20)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color(nsColor: .underPageBackgroundColor), in: RoundedRectangle(cornerRadius: 12))
            CodeList(scan: scan, ink: ink, live: false)
        }
        .padding(20)
    }
}

struct CodeList: View {
    let scan: Scan
    let ink: Color
    let live: Bool
    @State private var copied: UUID?

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Group {
                if scan.allCodes.isEmpty {
                    Text("No codes found")
                } else if scan.allCodes.count == 1 {
                    Text("1 code found")
                } else {
                    Text("\(scan.allCodes.count) codes found")
                }
            }
            .font(.title3.bold())
            if scan.codes.isEmpty {
                Text("Use a clear image showing the entire code, or scan again.").foregroundStyle(.secondary)
            }
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    ForEach(Array(scan.allCodes.enumerated()), id: \.element.id) { index, code in
                        if !live && index == scan.codes.count {
                            Text("Codes from other frames").font(.callout).foregroundStyle(.secondary)
                        }
                        HStack {
                            let prefix = live || index >= scan.codes.count ? "" : "\(index + 1) · "
                            Text(prefix + code.format).font(.headline).foregroundStyle(ink)
                            Spacer()
                            if let text = code.text {
                                Button(copied == code.id ? "Copied" : "Copy") {
                                    NSPasteboard.general.clearContents()
                                    if NSPasteboard.general.setString(text, forType: .string) {
                                        copied = code.id
                                    }
                                }
                            }
                        }
                        Text(verbatim: code.text ?? String(localized: "This code contains non-text data."))
                            .font(.system(.body, design: .monospaced))
                            .textSelection(.enabled)
                            .fixedSize(horizontal: false, vertical: true)
                        Divider()
                    }
                }
            }
        }
        .frame(minWidth: 235, idealWidth: 280, maxWidth: 325)
    }
}
