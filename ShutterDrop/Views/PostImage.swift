import Photos
import SwiftUI
import UIKit

/// A post's photo, loaded from Photos or from ShutterDrop's own copy.
struct PostImage: View {
    let post: Post
    /// The size to load, in points. Photos returns an image that covers it,
    /// so a portrait photo comes back taller than this and a landscape one wider.
    var loadSize: CGSize = CGSize(width: 120, height: 120)
    /// `.fill` crops the photo to fill the view's frame, for thumbnails.
    /// `.fit` shows the whole photo at its own shape, portrait or landscape.
    var contentMode: ContentMode = .fill

    @Environment(Intake.self) private var intake
    @Environment(\.displayScale) private var scale
    @State private var image: UIImage?
    /// Width over height, known from Photos before the image loads, so a
    /// fitted photo's space doesn't jump when it arrives.
    @State private var aspectRatio: CGFloat?

    var body: some View {
        Group {
            switch contentMode {
            case .fill:
                ZStack {
                    Palette.raised
                    if let image {
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFill()
                    } else {
                        placeholderSymbol
                    }
                }
                .clipped()
            case .fit:
                if let image {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFit()
                } else {
                    Palette.raised
                        .aspectRatio(aspectRatio ?? 4 / 3, contentMode: .fit)
                        .overlay { placeholderSymbol }
                }
            }
        }
        .accessibilityLabel(post.altText.isEmpty ? Text("Photo") : Text(post.altText))
        .task(id: post.assetID) { image = await load() }
    }

    private var placeholderSymbol: some View {
        Image(systemName: "photo")
            .font(.title2)
            .foregroundStyle(Palette.secondaryText)
    }

    private func load() async -> UIImage? {
        let pixels = CGSize(width: loadSize.width * scale, height: loadSize.height * scale)
        if let name = post.localImageName, let data = LocalImageStore.data(named: name) {
            let maxPixels = Int(max(pixels.width, pixels.height))
            return await PhotoDetailsReader.preview(data, maxPixelSize: maxPixels).map { UIImage(cgImage: $0) }
        }
        guard let asset = intake.library.asset(withID: post.assetID) else { return nil }
        if asset.pixelWidth > 0, asset.pixelHeight > 0 {
            aspectRatio = CGFloat(asset.pixelWidth) / CGFloat(asset.pixelHeight)
        }
        return await intake.library.image(for: asset, size: pixels)
    }
}

/// One row in the Queue and Posted lists.
struct PostRow: View {
    @Environment(Intake.self) private var intake
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let post: Post

    var body: some View {
        HStack(spacing: 12) {
            PostImage(post: post)
                .frame(width: 60, height: 60)
                .clipShape(.rect(cornerRadius: 10))
            VStack(alignment: .leading, spacing: 2) {
                Text(post.location.isEmpty ? "No location" : post.location)
                    .foregroundStyle(post.location.isEmpty ? Palette.secondaryText : Palette.text)
                    // Two lines hold most place names; the largest text
                    // sizes fit only a few letters a line, so they get more.
                    .lineLimit(dynamicTypeSize.isAccessibilitySize ? 4 : 2)
                Text(post.dateText.isEmpty ? "No date" : post.dateText)
                    .font(.subheadline)
                    .foregroundStyle(Palette.secondaryText)
            }
            // Takes the row's spare width, so a place name wraps only when it has to.
            .frame(maxWidth: .infinity, alignment: .leading)
            if post.processedAt == nil {
                // Photos are read one at a time: a spinner on the one being
                // read, a clock on the ones waiting their turn.
                if intake.processingID == post.assetID {
                    ProgressView()
                        .accessibilityLabel("Reading photo details")
                } else {
                    Image(systemName: "clock")
                        .foregroundStyle(Palette.secondaryText)
                        .accessibilityLabel("Waiting to read photo details")
                }
            }
        }
        .padding(.vertical, 2)
    }
}
