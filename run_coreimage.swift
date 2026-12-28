import CoreImage
import Foundation

let fm = FileManager.default
try fm.createDirectory(atPath: "out", withIntermediateDirectories: true)

let ctx = CIContext()
let srgb = CGColorSpace(name: CGColorSpace.sRGB)!
let randImg = CIFilter(name: "CIRandomGenerator")!.outputImage!

let bigNoise = randImg
    .transformed(by: CGAffineTransform(scaleX: 20.0, y: 20.0))
    .applyingFilter("CIGaussianBlur", parameters: [kCIInputRadiusKey: 6.0])

func save(_ img: CIImage, _ name: String) throws {
    let url = URL(fileURLWithPath: "out/\(name)")
    try ctx.writePNGRepresentation(of: img, to: url, format: .RGBA8, colorSpace: srgb)
    print("Saved out/\(name)")
}

let src = CIImage(contentsOf: URL(fileURLWithPath: "test_pattern.png"))!
let H = src.extent.height

let topDownRows: [(CGFloat, CGFloat)] = [(118, 160), (298, 340), (478, 520), (658, 700)]
let rects = topDownRows.map { (y0, y1) in
    CGRect(x: 1275, y: H - y1, width: 476, height: y1 - y0)
}

func applyToRects(_ transform: (CIImage, CGRect) -> CIImage) -> CIImage {
    var out = src
    for r in rects {
        let patch = src.cropped(to: r)
        let processed = transform(patch, r).cropped(to: r)
        out = processed.composited(over: out)
    }
    return out.cropped(to: src.extent)
}

// 1) Pure CIGaussianBlur (radius = 30)
let gauss30 = applyToRects { patch, _ in
    patch.clampedToExtent()
        .applyingFilter("CIGaussianBlur", parameters: [kCIInputRadiusKey: 30.0])
}
try save(gauss30, "coreimage_gauss_r30.png")

// 2) CIDisplacementDistortion (scaled CIRandomGenerator, scale = 60) + Blur 28
let disp = applyToRects { patch, r in
    let w = patch.clampedToExtent()
        .applyingFilter("CIDisplacementDistortion", parameters: [
            "inputDisplacementImage": bigNoise.cropped(to: r),
            kCIInputScaleKey: 60.0
        ])
    return w.cropped(to: r).clampedToExtent()
        .applyingFilter("CIGaussianBlur", parameters: [kCIInputRadiusKey: 28.0])
}
try save(disp, "coreimage_disp_s60_r28.png")

// 3) CIGlassDistortion (scaled CIRandomGenerator, scale = 60) + Blur 28
let glass = applyToRects { patch, r in
    let w = patch.clampedToExtent()
        .applyingFilter("CIGlassDistortion", parameters: [
            "inputTexture": bigNoise.cropped(to: r),
            kCIInputCenterKey: CIVector(x: r.midX, y: r.midY),
            kCIInputScaleKey: 60.0
        ])
    return w.cropped(to: r).clampedToExtent()
        .applyingFilter("CIGaussianBlur", parameters: [kCIInputRadiusKey: 28.0])
}
try save(glass, "coreimage_glass_s60_r28.png")
