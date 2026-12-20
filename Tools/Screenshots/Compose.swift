// Frames one raw simulator screenshot for the App Store: the brand's indigo background, a
// caption on top and the screenshot below it, at the screenshot's own pixel size.
//
// Usage: swift Tools/Screenshots/Compose.swift <raw.png> <out.png> <caption>
import AppKit
import SwiftUI

let arguments = CommandLine.arguments
guard arguments.count == 4, let raw = NSImage(contentsOfFile: arguments[1]),
      let rep = raw.representations.first
else {
    FileHandle.standardError.write(Data("usage: Compose.swift <raw.png> <out.png> <caption>\n".utf8))
    exit(1)
}
let size = CGSize(width: rep.pixelsWide, height: rep.pixelsHigh)
let caption = arguments[3]

struct Frame: View {
    let screenshot: NSImage
    let size: CGSize
    let caption: String

    var body: some View {
        let width = size.width
        // iPad and the open iPhone Duo have squarer, rounder-cornered screens than iPhone. On a
        // screen wider than it is tall (the open Duo), size everything from the height instead.
        let isPad = size.width / size.height > 0.6
        let isWide = size.width > size.height
        let unit = isWide ? size.height : width
        let shotScale = isPad ? 0.80 : 0.84
        ZStack(alignment: .top) {
            LinearGradient(
                colors: [Color(red: 0.149, green: 0.122, blue: 0.420), Color(red: 0.071, green: 0.055, blue: 0.149)],
                startPoint: .top, endPoint: .bottom
            )
            RadialGradient(
                colors: [Color(red: 0.55, green: 0.42, blue: 1).opacity(0.35), .clear],
                center: .init(x: 0.5, y: 0.55), startRadius: 0, endRadius: width * 0.8
            )
            VStack(spacing: 0) {
                Text(caption)
                    .font(.system(size: unit * (isPad ? 0.052 : 0.074), weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.center)
                    .lineSpacing(unit * 0.008)
                    .frame(width: width * 0.86, height: size.height * (isPad ? 0.15 : 0.17))
                    .padding(.top, size.height * 0.03)
                Image(nsImage: screenshot)
                    .resizable()
                    .frame(width: width * shotScale, height: size.height * shotScale)
                    .clipShape(.rect(cornerRadius: unit * (isPad ? 0.035 : 0.11)))
                    .overlay {
                        RoundedRectangle(cornerRadius: unit * (isPad ? 0.035 : 0.11))
                            .strokeBorder(.white.opacity(0.18), lineWidth: unit * 0.004)
                    }
                    .shadow(color: .black.opacity(0.5), radius: unit * 0.03, y: unit * 0.01)
            }
        }
        .frame(width: size.width, height: size.height, alignment: .top)
        .clipped()
    }
}

MainActor.assumeIsolated {
    let renderer = ImageRenderer(content: Frame(screenshot: raw, size: size, caption: caption))
    renderer.scale = 1
    guard let cgImage = renderer.cgImage else { exit(1) }
    let bitmap = NSBitmapImageRep(cgImage: cgImage)
    // App Store Connect rejects screenshots with an alpha channel.
    guard let png = bitmap.representation(using: .png, properties: [:]) else { exit(1) }
    try? png.write(to: URL(filePath: arguments[2]))
}
