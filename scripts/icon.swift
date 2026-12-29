// SPDX-License-Identifier: GPL-2.0-or-later
import AppKit
for n in [120,180] {
    let bitmap=NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:n,pixelsHigh:n,bitsPerSample:8,samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:0,bitsPerPixel:0)!
    let c=NSGraphicsContext(bitmapImageRep:bitmap)!.cgContext
    c.scaleBy(x:CGFloat(n)/180,y:CGFloat(n)/180)
    c.setFillColor(red:0.03,green:0.08,blue:0.14,alpha:1)
    c.fill(CGRect(x:0,y:0,width:180,height:180))
    c.setLineCap(.round)
    c.setLineWidth(15)
    for (i,y) in [106,73].enumerated(){
        c.setStrokeColor(red:0.36,green:i==0 ? 0.94:0.64,blue:i==0 ? 0.81:1,alpha:1)
        c.move(to:CGPoint(x:38,y:y-9))
        c.addCurve(to:CGPoint(x:142,y:y+9),control1:CGPoint(x:80,y:y+45),control2:CGPoint(x:100,y:y-45))
        c.strokePath()
    }
    try bitmap.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:"\(CommandLine.arguments[1])/Icon60@\(n/60)x.png"))
}
