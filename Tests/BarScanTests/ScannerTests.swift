import CoreImage
import CoreImage.CIFilterBuiltins
import XCTest
@testable import BarScan

final class ScannerTests: XCTestCase {
    private let context = CIContext()

    private func scan(_ codes: [CIImage]) throws -> Scan {
        let background = CIImage(color: .white).cropped(to: CGRect(x: 0, y: 0, width: 900, height: 640))
        let image = codes.reduce(background) { $1.composited(over: $0) }
        let data = try XCTUnwrap(context.pngRepresentation(
            of: image, format: .RGBA8, colorSpace: CGColorSpaceCreateDeviceRGB()
        ))
        return try Scanner.image(data)
    }

    private func qr(_ value: String) throws -> CIImage {
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(value.utf8)
        return try XCTUnwrap(filter.outputImage)
            .transformed(by: CGAffineTransform(scaleX: 10, y: 10))
            .transformed(by: CGAffineTransform(translationX: 50, y: 340))
    }

    private func barcode() throws -> CIImage {
        let filter = CIFilter.code128BarcodeGenerator()
        filter.message = Data("DEMO-123".utf8)
        filter.barcodeHeight = 40
        return try XCTUnwrap(filter.outputImage)
            .transformed(by: CGAffineTransform(scaleX: 4, y: 4))
            .transformed(by: CGAffineTransform(translationX: 50, y: 70))
    }

    func testImageWithTwoCodes() throws {
        let result = try scan([qr("Hello"), barcode()])
        XCTAssertEqual(result.codes.map(\.format), ["QR", "Code128"])
        XCTAssertEqual(result.codes.compactMap(\.text), ["Hello", "DEMO-123"])
        let first = try XCTUnwrap(result.codes.first)
        let last = try XCTUnwrap(result.codes.last)
        XCTAssertLessThan(first.bounds.midY, last.bounds.midY)
    }

    func testCameraCombinesFramesAndKeepsTheBestPreview() throws {
        let first = try scan([qr("Hello")])
        let both = try scan([qr("Hello"), barcode()])
        let last = try scan([qr("World")])
        var batch = CameraBatch()
        XCTAssertNotNil(batch.add(first.codes) { first.image })
        XCTAssertNil(batch.add(first.codes) { first.image })
        XCTAssertNotNil(batch.add(both.codes) { both.image })
        XCTAssertNil(batch.add([]) { first.image })
        let result = try XCTUnwrap(batch.add(last.codes) { last.image })
        XCTAssertEqual(result.codes.compactMap(\.text), ["Hello", "DEMO-123"])
        XCTAssertEqual(result.additional.compactMap(\.text), ["World"])
        XCTAssertTrue(result.image === both.image)
    }

    func testBlankAndInvalidImages() throws {
        XCTAssertTrue(try scan([]).codes.isEmpty)
        XCTAssertThrowsError(try Scanner.image(Data("not an image".utf8)))
    }
}
