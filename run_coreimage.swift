import CoreImage
import Foundation

let fm = FileManager.default
try fm.createDirectory(atPath: "out", withIntermediateDirectories: true)

let ctx = CIContext() // defaults to linearSRGB working color space
let srgb = CGColorSpace(name: CGColorSpace.sRGB)!

func save(_ img: CIImage, _ name: String) throws {
    let url = URL(fileURLWithPath: "out/\(name)")
    try ctx.writePNGRepresentation(of: img, to: url, format: .RGBA8, colorSpace: srgb)
    print("Saved out/\(name) (\(Int(img.extent.width))x\(Int(img.extent.height)))")
}

// 1) Reference 512x512 CIRandomGenerator tile (same across macOS)
let randImg = CIFilter(name: "CIRandomGenerator")!.outputImage!
let rand512 = randImg.cropped(to: CGRect(x: 0, y: 0, width: 512, height: 512))
try save(rand512, "cirandom_512.png")

// 2) Run test_pattern.png (if present in repo root)
let srcURL = URL(fileURLWithPath: "test_pattern.png")
if let src = CIImage(contentsOf: srcURL) {
    let ext = src.extent
    let imgH = ext.height
    let rowYsTopLeft: [CGFloat] = [120, 300, 480, 660]

    func applyToBoxes(_ transform: (CIImage) -> CIImage) -> CIImage {
        var result = src
        for yTop in rowYsTopLeft {
            let yBottom = imgH - (yTop + 40.0)
            let boxRect = CGRect(x: 1275.0, y: yBottom, width: 476.0, height: 40.0)
            let processed = transform(src).cropped(to: boxRect)
            result = processed.composited(over: result)
        }
        return result.cropped(to: ext)
    }

    // Pure CIGaussianBlur (r=16) in linearSRGB with clampedToExtent (masked to 476x40 boxes)
    let gauss = applyToBoxes { img in
        img.clampedToExtent()
           .applyingFilter("CIGaussianBlur", parameters: [kCIInputRadiusKey: 16.0])
    }
    try save(gauss, "coreimage_gauss_r16.png")

    // Smooth warp from CIRandomGenerator -> CIDisplacementDistortion -> CIGaussianBlur
    let smoothNoise = randImg
        .applyingFilter("CIGaussianBlur", parameters: [kCIInputRadiusKey: 12.0])
        .cropped(to: ext)

    let advBlur = applyToBoxes { img in
        let warped = img
            .clampedToExtent()
            .applyingFilter("CIDisplacementDistortion", parameters: [
                "inputDisplacementImage": smoothNoise,
                kCIInputScaleKey: 20.0
            ])
        return warped
            .clampedToExtent()
            .applyingFilter("CIGaussianBlur", parameters: [kCIInputRadiusKey: 16.0])
    }
    try save(advBlur, "coreimage_warp_blur.png")
} else {
    print("test_pattern.png not found — exported cirandom_512.png only.")
}
