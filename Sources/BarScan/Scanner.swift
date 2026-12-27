import CoreImage
import ImageIO
import Vision

struct Barcode: Identifiable {
    struct Key: Hashable {
        let format: String
        let payload: Data?
    }

    let id = UUID()
    let format: String
    let text: String?
    let bounds: CGRect
    let key: Key

    init(_ observation: VNBarcodeObservation) {
        format = observation.symbology.rawValue.replacingOccurrences(of: "VNBarcodeSymbology", with: "")
        text = observation.payloadStringValue
        key = Key(format: format, payload: observation.payloadData ?? text.map { Data($0.utf8) })
        let box = observation.boundingBox
        bounds = CGRect(x: box.minX, y: 1 - box.maxY, width: box.width, height: box.height)
    }
}

struct Scan {
    let image: CGImage
    let codes: [Barcode]
    var additional: [Barcode] = []
    var allCodes: [Barcode] { codes + additional }
}

// Keep the frame containing the most codes. Coordinates only apply to that frame.
struct CameraBatch {
    private(set) var best: Scan?
    private var seen = Set<Barcode.Key>()

    mutating func add(_ detected: [Barcode], image: () throws -> CGImage) rethrows -> Scan? {
        var visible = Set<Barcode.Key>()
        let frame = detected.filter { visible.insert($0.key).inserted }
        let newCodes = frame.filter { !seen.contains($0.key) }
        if frame.count > (best?.codes.count ?? 0) {
            let others = best?.allCodes.filter { !visible.contains($0.key) } ?? []
            best = Scan(image: try image(), codes: frame, additional: others)
        } else if !newCodes.isEmpty {
            best?.additional.append(contentsOf: newCodes)
        } else {
            return nil
        }
        seen.formUnion(visible)
        return best
    }
}

enum Scanner {
    static func read(_ handler: VNImageRequestHandler) throws -> [Barcode] {
        let request = VNDetectBarcodesRequest()
        try handler.perform([request])
        return (request.results ?? []).map(Barcode.init).sorted {
            $0.bounds.minY < $1.bounds.minY
        }
    }

    static func image(_ data: Data) throws -> Scan {
        let options = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: 5000
        ] as CFDictionary
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options) else {
            throw CocoaError(.fileReadCorruptFile)
        }
        let codes = try read(VNImageRequestHandler(cgImage: image))
        return Scan(image: image, codes: codes)
    }

    static func cameraFrame(_ buffer: CVPixelBuffer, context: CIContext, batch: inout CameraBatch) throws -> Scan? {
        let codes = try read(VNImageRequestHandler(cvPixelBuffer: buffer))
        return try batch.add(codes) {
            let frame = CIImage(cvPixelBuffer: buffer)
            guard let image = context.createCGImage(frame, from: frame.extent) else {
                throw CocoaError(.fileReadCorruptFile)
            }
            return image
        }
    }
}
