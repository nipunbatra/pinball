#!/usr/bin/env swift
// Renders the app icon from the game's own visual language: a chrome ball on a
// deep-space field, crossed by an orbit arc. Deliberately simple — the icon has
// to read at 60pt, so there is one subject and one gesture.
//
//   swift tools/make_icon.swift NovaTilt/Assets.xcassets/AppIcon.appiconset/Icon-1024.png

import AppKit
import CoreGraphics
import Foundation

let side = 1024
let out = CommandLine.arguments.count > 1
    ? CommandLine.arguments[1]
    : "Icon-1024.png"

guard let ctx = CGContext(data: nil, width: side, height: side,
                          bitsPerComponent: 8, bytesPerRow: 0,
                          space: CGColorSpaceCreateDeviceRGB(),
                          bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)
else { fatalError("cannot create context") }

let S = CGFloat(side)
func rgb(_ r: Double, _ g: Double, _ b: Double, _ a: Double = 1) -> CGColor {
    CGColor(red: r/255, green: g/255, blue: b/255, alpha: a)
}
func radial(_ colors: [CGColor], _ locs: [CGFloat], at c: CGPoint, r: CGFloat) {
    guard let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                             colors: colors as CFArray, locations: locs) else { return }
    ctx.drawRadialGradient(g, startCenter: c, startRadius: 0,
                           endCenter: c, endRadius: r, options: [])
}

// 1. deep space base
if let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                      colors: [rgb(22, 34, 78), rgb(10, 16, 42), rgb(4, 6, 16)] as CFArray,
                      locations: [0, 0.55, 1]) {
    ctx.drawLinearGradient(g, start: CGPoint(x: 0, y: S),
                           end: CGPoint(x: 0, y: 0), options: [])
}

// 2. nebula
radial([rgb(96, 52, 200, 0.55), rgb(96, 52, 200, 0)], [0, 1],
       at: CGPoint(x: S * 0.30, y: S * 0.74), r: S * 0.55)
radial([rgb(20, 118, 200, 0.45), rgb(20, 118, 200, 0)], [0, 1],
       at: CGPoint(x: S * 0.78, y: S * 0.34), r: S * 0.50)

// 3. stars
for _ in 0..<160 {
    let a = Double.random(in: 0.25...0.95)
    ctx.setFillColor(rgb(220, 236, 255, a))
    let r = CGFloat.random(in: 1.5...4.5)
    ctx.fillEllipse(in: CGRect(x: .random(in: 0...S), y: .random(in: 0...S),
                               width: r, height: r))
}

// 4. orbit arc sweeping behind the ball
ctx.saveGState()
ctx.translateBy(x: S * 0.5, y: S * 0.545)
ctx.rotate(by: -0.42)
ctx.setLineCap(.round)
ctx.setStrokeColor(rgb(120, 205, 255, 0.30))
ctx.setLineWidth(S * 0.055)
ctx.addArc(center: .zero, radius: S * 0.305, startAngle: .pi * 0.08,
           endAngle: .pi * 0.92, clockwise: false)
ctx.strokePath()
ctx.setStrokeColor(rgb(210, 240, 255, 0.85))
ctx.setLineWidth(S * 0.016)
ctx.addArc(center: .zero, radius: S * 0.305, startAngle: .pi * 0.10,
           endAngle: .pi * 0.90, clockwise: false)
ctx.strokePath()
ctx.restoreGState()

// 5. the ball — chrome sphere, lit from upper left
let c = CGPoint(x: S * 0.5, y: S * 0.555)
let br = S * 0.180

ctx.setShadow(offset: CGSize(width: 0, height: -S * 0.02), blur: S * 0.09,
              color: rgb(0, 0, 0, 0.75))
ctx.setFillColor(rgb(150, 170, 200))
ctx.fillEllipse(in: CGRect(x: c.x - br, y: c.y - br, width: br * 2, height: br * 2))
ctx.setShadow(offset: .zero, blur: 0, color: nil)

ctx.saveGState()
ctx.addEllipse(in: CGRect(x: c.x - br, y: c.y - br, width: br * 2, height: br * 2))
ctx.clip()
radial([rgb(255, 255, 255), rgb(232, 240, 252), rgb(168, 184, 212),
        rgb(96, 112, 148), rgb(38, 48, 78)],
       [0, 0.16, 0.46, 0.74, 1],
       at: CGPoint(x: c.x - br * 0.40, y: c.y + br * 0.44), r: br * 1.55)
// warm bounce from the playfield below
if let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                      colors: [rgb(255, 176, 70, 0.30), rgb(0, 0, 0, 0)] as CFArray,
                      locations: [0, 1]) {
    ctx.drawLinearGradient(g, start: CGPoint(x: c.x, y: c.y - br),
                           end: CGPoint(x: c.x, y: c.y), options: [])
}
ctx.restoreGState()

// specular highlights
ctx.setFillColor(rgb(255, 255, 255, 0.97))
ctx.saveGState()
ctx.translateBy(x: c.x - br * 0.36, y: c.y + br * 0.42)
ctx.rotate(by: 0.6)
ctx.fillEllipse(in: CGRect(x: -br * 0.26, y: -br * 0.17,
                           width: br * 0.52, height: br * 0.34))
ctx.restoreGState()
ctx.setFillColor(rgb(255, 255, 255, 0.5))
ctx.fillEllipse(in: CGRect(x: c.x + br * 0.24, y: c.y + br * 0.10,
                           width: br * 0.17, height: br * 0.17))

// 6. flipper hinting the game, lower left
ctx.saveGState()
ctx.translateBy(x: S * 0.215, y: S * 0.250)
ctx.rotate(by: 0.46)
ctx.setLineCap(.round)
ctx.setStrokeColor(rgb(12, 20, 40))
ctx.setLineWidth(S * 0.078)
ctx.move(to: .zero); ctx.addLine(to: CGPoint(x: S * 0.215, y: 0)); ctx.strokePath()
ctx.setStrokeColor(rgb(190, 210, 245))
ctx.setLineWidth(S * 0.056)
ctx.move(to: .zero); ctx.addLine(to: CGPoint(x: S * 0.215, y: 0)); ctx.strokePath()
ctx.setStrokeColor(rgb(255, 255, 255, 0.85))
ctx.setLineWidth(S * 0.016)
ctx.move(to: CGPoint(x: 0, y: S * 0.014))
ctx.addLine(to: CGPoint(x: S * 0.215, y: S * 0.014)); ctx.strokePath()
ctx.restoreGState()

// mirrored flipper, lower right
ctx.saveGState()
ctx.translateBy(x: S * 0.785, y: S * 0.250)
ctx.rotate(by: .pi - 0.46)
ctx.setLineCap(.round)
ctx.setStrokeColor(rgb(12, 20, 40))
ctx.setLineWidth(S * 0.078)
ctx.move(to: .zero); ctx.addLine(to: CGPoint(x: S * 0.215, y: 0)); ctx.strokePath()
ctx.setStrokeColor(rgb(190, 210, 245))
ctx.setLineWidth(S * 0.056)
ctx.move(to: .zero); ctx.addLine(to: CGPoint(x: S * 0.215, y: 0)); ctx.strokePath()
ctx.restoreGState()

// 7. vignette
if let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                      colors: [rgb(0, 0, 0, 0), rgb(0, 0, 0, 0.55)] as CFArray,
                      locations: [0.55, 1]) {
    ctx.drawRadialGradient(g, startCenter: CGPoint(x: S/2, y: S/2), startRadius: 0,
                           endCenter: CGPoint(x: S/2, y: S/2), endRadius: S * 0.78,
                           options: [])
}

guard let image = ctx.makeImage() else { fatalError("no image") }
var rep = NSBitmapImageRep(cgImage: image)
if rep.hasAlpha { rep = rep.converting(to: .deviceRGB, renderingIntent: .default) ?? rep }
guard let data = rep.representation(using: .png, properties: [:]) else {
    fatalError("no png")
}
try data.write(to: URL(fileURLWithPath: out))
print("wrote \(out) (\(side)x\(side), \(data.count) bytes)")
