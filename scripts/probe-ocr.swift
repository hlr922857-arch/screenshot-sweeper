// 一次性评估脚本：统计图片的 Vision OCR 文字量与截图启发式指标。
// 用法：swift scripts/probe-ocr.swift <图片目录>
import Foundation
import Vision
import AppKit

let dir = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "."
let fm = FileManager.default
let files = (try? fm.contentsOfDirectory(atPath: dir))?.filter {
    ["jpg", "jpeg", "png"].contains(($0 as NSString).pathExtension.lowercased())
}.sorted() ?? []

for name in files {
    let path = (dir as NSString).appendingPathComponent(name)
    guard let img = NSImage(contentsOfFile: path),
          let tiff = img.tiffRepresentation,
          let rep = NSBitmapImageRep(data: tiff),
          let cg = rep.cgImage else { continue }

    let req = VNRecognizeTextRequest()
    req.recognitionLevel = .accurate
    req.recognitionLanguages = ["zh-Hans", "en-US"]
    req.usesLanguageCorrection = false
    let handler = VNImageRequestHandler(cgImage: cg, options: [:])
    try? handler.perform([req])
    let lines = (req.results ?? []).compactMap { $0.topCandidates(1).first?.string }
    let chars = lines.joined().replacingOccurrences(of: " ", with: "").count

    let w = cg.width, h = cg.height
    let ratio = Double(max(w, h)) / Double(min(w, h))
    print(String(format: "%4dx%-4d ratio=%.2f obs=%-3d chars=%-4d %@",
                 w, h, ratio, lines.count, chars, name))
}
