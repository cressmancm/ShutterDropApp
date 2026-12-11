import Foundation

/// What the queue shows: posts at a stage of being filled in, from one camera,
/// or matching a search. Not saved; the queue opens on every photo.
struct QueueFilter: Equatable {
    /// How far along a post is.
    enum Status: String, CaseIterable, Identifiable {
        case all
        case readyToPost
        case needsCaption
        case needsHashtags
        case needsAltText
        case needsLocation

        var id: Self { self }

        var title: String {
            switch self {
            case .all: "All Photos"
            case .readyToPost: "Ready to Post"
            case .needsCaption: "Needs Caption"
            case .needsHashtags: "Needs Hashtags"
            case .needsAltText: "Needs Alt Text"
            case .needsLocation: "Needs Location"
            }
        }

        var systemImage: String {
            switch self {
            case .all: "photo.stack"
            case .readyToPost: "checkmark.seal"
            case .needsCaption: "text.quote"
            case .needsHashtags: "number.sign"
            case .needsAltText: "text.below.photo"
            case .needsLocation: "mappin.slash"
            }
        }

        /// The statuses to offer: alt text only matters when the user wants it.
        static func options(altTextWanted: Bool) -> [Status] {
            allCases.filter { altTextWanted || $0 != .needsAltText }
        }
    }

    var status = Status.all
    /// A camera model, as read from the photo; nil for every camera.
    var camera: String?
    var searchText = ""

    /// Whether the status or camera narrows the queue; search shows on its own.
    var isFiltering: Bool { status != .all || camera != nil }

    var isActive: Bool { isFiltering || !searchText.trimmed.isEmpty }

    /// Back to every status and camera, keeping any search.
    mutating func clearFilters() {
        status = .all
        camera = nil
    }

    /// The posts this filter lets through, in the order given.
    func apply(to posts: [Post], altTextWanted: Bool) -> [Post] {
        guard isActive else { return posts }
        return posts.filter { matches($0, altTextWanted: altTextWanted) }
    }

    /// `altTextWanted` is whether the user wants alt text; when they don't, a
    /// post can be ready without it.
    func matches(_ post: Post, altTextWanted: Bool) -> Bool {
        if let camera, post.cameraModel != camera { return false }
        let query = searchText.trimmed
        if !query.isEmpty,
           ![post.location, post.caption, post.hashtags].contains(where: { $0.localizedStandardContains(query) }) {
            return false
        }
        // Alt text and the place are filled in as a photo is read, so a photo
        // still waiting isn't missing them yet.
        let isRead = post.processedAt != nil || post.source == .sample
        switch status {
        case .all:
            return true
        case .readyToPost:
            return isRead
                && !post.caption.trimmed.isEmpty
                && !post.hashtags.trimmed.isEmpty
                && (!altTextWanted || !post.altText.trimmed.isEmpty)
        case .needsCaption:
            return post.caption.trimmed.isEmpty
        case .needsHashtags:
            return post.hashtags.trimmed.isEmpty
        case .needsAltText:
            return isRead && post.altText.trimmed.isEmpty
        case .needsLocation:
            return isRead && post.location.trimmed.isEmpty
        }
    }

    /// The cameras in `posts`, for the camera picker, alphabetized.
    static func cameras(in posts: [Post]) -> [String] {
        Set(posts.map(\.cameraModel).filter { !$0.trimmed.isEmpty })
            .sorted { $0.localizedStandardCompare($1) == .orderedAscending }
    }
}
