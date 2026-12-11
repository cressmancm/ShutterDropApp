import Foundation
import Testing
@testable import ShutterDrop

@MainActor
@Suite("Queue filter")
struct QueueFilterTests {
    /// A read photo with everything filled in but what the test leaves out.
    func post(
        caption: String = "Golden hour over the old town.",
        hashtags: String = "#puertovallarta",
        altText: String = "A cobblestone street at sunset.",
        location: String = "Zona Romántica, Puerto Vallarta, Jal.",
        camera: String = "NIKON Z 8",
        read: Bool = true
    ) -> Post {
        let post = Post(assetID: UUID().uuidString, source: .album)
        post.caption = caption
        post.hashtags = hashtags
        post.altText = altText
        post.location = location
        post.cameraModel = camera
        post.processedAt = read ? .now : nil
        return post
    }

    func filter(_ status: QueueFilter.Status) -> QueueFilter {
        QueueFilter(status: status)
    }

    @Test func allLetsEverythingThrough() {
        let posts = [post(), post(caption: ""), post(read: false)]
        #expect(QueueFilter().apply(to: posts, altTextWanted: true).count == 3)
    }

    @Test func readyNeedsCaptionHashtagsAndAltText() {
        let ready = filter(.readyToPost)
        #expect(ready.matches(post(), altTextWanted: true))
        #expect(!ready.matches(post(caption: ""), altTextWanted: true))
        #expect(!ready.matches(post(caption: "  \n"), altTextWanted: true))
        #expect(!ready.matches(post(hashtags: ""), altTextWanted: true))
        #expect(!ready.matches(post(altText: ""), altTextWanted: true))
        #expect(!ready.matches(post(read: false), altTextWanted: true))
    }

    @Test func readyWithoutAltTextWhenTheUserDoesNotWantIt() {
        #expect(filter(.readyToPost).matches(post(altText: ""), altTextWanted: false))
    }

    @Test func readyWithoutLocation() {
        // Photos with no GPS never get a place, and the post drops the line.
        #expect(filter(.readyToPost).matches(post(location: ""), altTextWanted: true))
    }

    @Test func needsCaptionAndHashtagsIncludePhotosStillBeingRead() {
        #expect(filter(.needsCaption).matches(post(caption: "", read: false), altTextWanted: true))
        #expect(!filter(.needsCaption).matches(post(), altTextWanted: true))
        #expect(filter(.needsHashtags).matches(post(hashtags: "", read: false), altTextWanted: true))
        #expect(!filter(.needsHashtags).matches(post(), altTextWanted: true))
    }

    @Test func needsAltTextAndLocationWaitForThePhotoToBeRead() {
        #expect(filter(.needsAltText).matches(post(altText: ""), altTextWanted: true))
        #expect(!filter(.needsAltText).matches(post(altText: "", read: false), altTextWanted: true))
        #expect(filter(.needsLocation).matches(post(location: ""), altTextWanted: true))
        #expect(!filter(.needsLocation).matches(post(location: "", read: false), altTextWanted: true))
    }

    @Test func altTextOptionOnlyWhenWanted() {
        #expect(QueueFilter.Status.options(altTextWanted: true).contains(.needsAltText))
        #expect(!QueueFilter.Status.options(altTextWanted: false).contains(.needsAltText))
    }

    @Test func camera() {
        let filter = QueueFilter(camera: "NIKON Z 8")
        #expect(filter.matches(post(), altTextWanted: true))
        #expect(!filter.matches(post(camera: "iPhone 17 Pro"), altTextWanted: true))
    }

    @Test func camerasAreDistinctSortedAndSkipBlanks() {
        let posts = [post(camera: "NIKON Z 8"), post(camera: "iPhone 17 Pro"), post(camera: "NIKON Z 8"), post(camera: "")]
        #expect(QueueFilter.cameras(in: posts) == ["iPhone 17 Pro", "NIKON Z 8"])
    }

    @Test func searchMatchesPlaceCaptionAndHashtags() {
        let photo = post()
        for query in ["vallarta", "GOLDEN", "#puerto", " romántica "] {
            #expect(QueueFilter(searchText: query).matches(photo, altTextWanted: true), "\(query)")
        }
        #expect(!QueueFilter(searchText: "Seattle").matches(photo, altTextWanted: true))
    }

    @Test func searchCombinesWithStatus() {
        let filter = QueueFilter(status: .needsCaption, searchText: "Vallarta")
        #expect(filter.matches(post(caption: ""), altTextWanted: true))
        #expect(!filter.matches(post(), altTextWanted: true))
        #expect(!filter.matches(post(caption: "", hashtags: "", location: "Seattle"), altTextWanted: true))
    }

    @Test func clearingKeepsTheSearch() {
        var filter = QueueFilter(status: .needsCaption, camera: "NIKON Z 8", searchText: "Vallarta")
        filter.clearFilters()
        #expect(filter == QueueFilter(searchText: "Vallarta"))
        #expect(!filter.isFiltering)
        #expect(filter.isActive)
    }
}
