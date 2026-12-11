import PhotosUI
import SwiftData
import SwiftUI

/// Photos waiting to be posted, newest date taken first.
struct QueueView: View {
    @Environment(\.modelContext) private var context
    @Environment(Intake.self) private var intake
    @Query(filter: #Predicate<Post> { !$0.isPosted }) private var posts: [Post]
    @State private var picked: [PhotosPickerItem] = []
    @State private var path: [Post] = []
    /// Starts on every photo each launch.
    @State private var filter = QueueFilter()
    @AppStorage(AppSettings.altTextGeneration) private var altTextWanted = true

    private var shownPosts: [Post] {
        filter.apply(to: posts.sortedByDateTaken, altTextWanted: altTextWanted)
    }

    /// Always shown once there are posts, so the title doesn't jump when
    /// background work starts and stops.
    private func subtitle(showing shown: Int) -> String {
        if let progress = intake.progress { return progress.line }
        if posts.isEmpty { return "" }
        return filter.isActive ? "\(shown) of \(posts.count) to post" : "\(posts.count) to post"
    }

    /// The camera picker's choices, keeping the chosen one even once its
    /// photos have left the queue.
    private var cameraOptions: [String] {
        var cameras = QueueFilter.cameras(in: posts)
        if let camera = filter.camera, !cameras.contains(camera) { cameras.append(camera) }
        return cameras
    }

    var body: some View {
        let shown = shownPosts
        NavigationStack(path: $path) {
            List {
                ForEach(shown) { post in
                    NavigationLink(value: post) {
                        PostRow(post: post)
                    }
                    .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                        Button("Mark Posted", systemImage: "checkmark.circle") {
                            withAnimation { post.setPosted(true) }
                        }
                        .tint(Palette.accent)
                        Button("Remove", systemImage: "trash", role: .destructive) {
                            Task { await intake.remove(post, in: context) }
                        }
                        .tint(Palette.destructive)
                    }
                }
                .listRowBackground(Palette.surface)
            }
            .scrollContentBackground(.hidden)
            .background(Palette.background)
            .overlay {
                if posts.isEmpty {
                    ContentUnavailableView {
                        Label("No Photos to Post", systemImage: "photo.stack")
                    } description: {
                        Text("Add photos to the ShutterDrop album in Photos, or choose some here.")
                    } actions: {
                        addPhotosPicker {
                            Text("Add Photos")
                        }
                        .buttonStyle(.bordered)
                    }
                } else if shown.isEmpty {
                    if filter.isFiltering {
                        ContentUnavailableView {
                            Label("No Matching Photos", systemImage: "line.3.horizontal.decrease")
                        } description: {
                            Text("Nothing in the queue matches this filter.")
                        } actions: {
                            Button("Clear Filters") { filter.clearFilters() }
                                .buttonStyle(.bordered)
                        }
                    } else {
                        ContentUnavailableView.search(text: filter.searchText)
                    }
                }
            }
            .searchable(text: $filter.searchText, prompt: "Places, captions, hashtags")
            .navigationTitle("Queue")
            // The large title and the + button share one line.
            .toolbarTitleDisplayMode(.inlineLarge)
            // "Reading 12 of 150 photos…" while new photos are filled in, and
            // "4 of 37 to post" while filtering.
            .navigationSubtitle(subtitle(showing: shown.count))
            .navigationDestination(for: Post.self) { PostDetailView(post: $0) }
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    filterMenu
                }
                ToolbarItem(placement: .primaryAction) {
                    addPhotosPicker {
                        Label("Add Photos", systemImage: "plus")
                    }
                }
            }
            .refreshable { await intake.syncAlbum(in: context) }
            .task {
                if DebugOptions.openFirstPost, let first = posts.sortedByDateTaken.first { path = [first] }
            }
            .onChange(of: picked) { _, items in
                guard !items.isEmpty else { return }
                Task {
                    await intake.add(items, in: context)
                    picked = []
                }
            }
            .onChange(of: altTextWanted) { _, wanted in
                if !wanted, filter.status == .needsAltText { filter.status = .all }
            }
        }
    }

    /// Status and camera filters; the icon fills in while one is on. (The
    /// toolbar tints every icon saffron, so colour can't show it.)
    private var filterMenu: some View {
        Menu {
            Picker("Show", selection: $filter.status) {
                ForEach(QueueFilter.Status.options(altTextWanted: altTextWanted)) { status in
                    Label(status.title, systemImage: status.systemImage)
                }
            }
            .pickerStyle(.inline)
            // A camera filter is only worth offering with more than one camera.
            if cameraOptions.count > 1 || filter.camera != nil {
                Picker("Camera", systemImage: "camera", selection: $filter.camera) {
                    Text("All Cameras").tag(String?.none)
                    ForEach(cameraOptions, id: \.self) { camera in
                        Text(camera).tag(Optional(camera))
                    }
                }
                .pickerStyle(.menu)
            }
            if filter.isFiltering {
                Button("Clear Filters", systemImage: "xmark") { filter.clearFilters() }
            }
        } label: {
            Label("Filter", systemImage: filter.isFiltering ? "line.3.horizontal.decrease.circle.fill" : "line.3.horizontal.decrease")
        }
        .accessibilityValue(filter.isFiltering ? "On" : "Off")
    }

    /// With library access the picker reports each photo's library ID, so a
    /// photo added both ways isn't queued twice. Without access it's left out:
    /// linking the picker to the library would bring up the permission prompt.
    @ViewBuilder
    private func addPhotosPicker<Label: View>(@ViewBuilder label: @escaping @Sendable () -> Label) -> some View {
        if intake.library.canReadAlbum {
            PhotosPicker(selection: $picked, matching: .images, photoLibrary: .shared(), label: label)
        } else {
            PhotosPicker(selection: $picked, matching: .images, label: label)
        }
    }
}

/// Photos that have been posted, newest date taken first.
struct PostedView: View {
    @Query(filter: #Predicate<Post> { $0.isPosted }) private var posts: [Post]

    var body: some View {
        NavigationStack {
            List {
                ForEach(posts.sortedByDateTaken) { post in
                    NavigationLink(value: post) {
                        PostRow(post: post)
                    }
                }
                .listRowBackground(Palette.surface)
            }
            .scrollContentBackground(.hidden)
            .background(Palette.background)
            .overlay {
                if posts.isEmpty {
                    ContentUnavailableView(
                        "Nothing Posted Yet",
                        systemImage: "checkmark.circle",
                        description: Text("Photos you mark as posted show up here.")
                    )
                }
            }
            .navigationTitle("Posted")
            .toolbarTitleDisplayMode(.inlineLarge)
            .navigationDestination(for: Post.self) { PostDetailView(post: $0) }
        }
    }
}

extension Array where Element == Post {
    /// Newest date taken first; photos without a date go last.
    var sortedByDateTaken: [Post] {
        sorted { ($0.dateTaken ?? .distantPast) > ($1.dateTaken ?? .distantPast) }
    }
}
