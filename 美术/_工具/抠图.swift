// 用 macOS 自带的「抠出主体」（Vision 的前景实例遮罩，和照片 App 长按抠图是同一个）去掉截图背景。
// 用法：swift 抠图.swift <输入图片> <输出.png>
// 输出是原分辨率的 PNG，背景透明；画面里有好几个主体时全部保留。
// 只要其中一个：swift 抠图.swift 输入 输出.png x y   （x、y 是 0～1 的比例，从左上角量，点在要的那个主体身上）
import Foundation
import Vision
import CoreImage
import CoreImage.CIFilterBuiltins

let args = CommandLine.arguments
guard args.count == 3 || args.count == 5 else { print("用法: swift 抠图.swift 输入 输出.png [x y]"); exit(1) }
let input = URL(fileURLWithPath: args[1]), output = URL(fileURLWithPath: args[2])
guard let image = CIImage(contentsOf: input) else { print("读不了: \(args[1])"); exit(1) }
let request = VNGenerateForegroundInstanceMaskRequest()
let handler = VNImageRequestHandler(ciImage: image)
do {
    try handler.perform([request])
    guard let result = request.results?.first else { print("没找到主体: \(args[1])"); exit(2) }
    var pick = result.allInstances
    if args.count == 5, let px = Double(args[3]), let py = Double(args[4]) {
        let labels = result.instanceMask
        CVPixelBufferLockBaseAddress(labels, .readOnly)
        let w = CVPixelBufferGetWidth(labels), h = CVPixelBufferGetHeight(labels)
        let row = CVPixelBufferGetBytesPerRow(labels)
        let base = CVPixelBufferGetBaseAddress(labels)!.assumingMemoryBound(to: UInt8.self)
        let label = Int(base[min(h - 1, Int(py * Double(h))) * row + min(w - 1, Int(px * Double(w)))])
        CVPixelBufferUnlockBaseAddress(labels, .readOnly)
        guard label > 0 else { print("那个点上没有主体: \(px), \(py)"); exit(2) }
        pick = IndexSet(integer: label)
    }
    let mask = try result.generateScaledMaskForImage(forInstances: pick, from: handler)
    let blend = CIFilter.blendWithMask()
    blend.inputImage = image
    blend.maskImage = CIImage(cvPixelBuffer: mask)
    blend.backgroundImage = CIImage.empty()
    let ctx = CIContext()
    try ctx.writePNGRepresentation(of: blend.outputImage!.cropped(to: image.extent), to: output,
                                   format: .RGBA8, colorSpace: CGColorSpace(name: CGColorSpace.sRGB)!)
    print("好了: \(args[2])（\(pick.count)/\(result.allInstances.count) 个主体）")
} catch { print("出错: \(error)"); exit(3) }
