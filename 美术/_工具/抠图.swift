// 用 macOS 自带的「抠出主体」（Vision 的前景实例遮罩，和照片 App 长按抠图是同一个）去掉截图背景。
// 用法：swift 抠图.swift <输入图片> <输出.png>
// 输出是原分辨率的 PNG，背景透明；画面里有好几个主体时全部保留。
import Foundation
import Vision
import CoreImage
import CoreImage.CIFilterBuiltins

let args = CommandLine.arguments
guard args.count == 3 else { print("用法: swift 抠图.swift 输入 输出.png"); exit(1) }
let input = URL(fileURLWithPath: args[1]), output = URL(fileURLWithPath: args[2])
guard let image = CIImage(contentsOf: input) else { print("读不了: \(args[1])"); exit(1) }
let request = VNGenerateForegroundInstanceMaskRequest()
let handler = VNImageRequestHandler(ciImage: image)
do {
    try handler.perform([request])
    guard let result = request.results?.first else { print("没找到主体: \(args[1])"); exit(2) }
    let mask = try result.generateScaledMaskForImage(forInstances: result.allInstances, from: handler)
    let blend = CIFilter.blendWithMask()
    blend.inputImage = image
    blend.maskImage = CIImage(cvPixelBuffer: mask)
    blend.backgroundImage = CIImage.empty()
    let ctx = CIContext()
    try ctx.writePNGRepresentation(of: blend.outputImage!.cropped(to: image.extent), to: output,
                                   format: .RGBA8, colorSpace: CGColorSpace(name: CGColorSpace.sRGB)!)
    print("好了: \(args[2])（\(result.allInstances.count) 个主体）")
} catch { print("出错: \(error)"); exit(3) }
