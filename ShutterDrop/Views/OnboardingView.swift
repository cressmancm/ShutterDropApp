import SwiftData
import SwiftUI

/// First launch: what ShutterDrop does, then photo access, Location Lookups
/// and alt text, each asked for when it's explained.
struct OnboardingView: View {
    enum Step: Int, CaseIterable {
        case welcome, photos, location, altText, ready

        /// The step a Debug build's `-onboardingStep` names, or the start.
        static var initial: Step {
            switch DebugOptions.onboardingStep {
            case "photos": .photos
            case "location": .location
            case "altText": .altText
            case "ready": .ready
            default: .welcome
            }
        }
    }

    @Environment(\.modelContext) private var context
    @Environment(Intake.self) private var intake
    @AppStorage(AppSettings.onboardingDone) private var onboardingDone = false
    @AppStorage(AppSettings.locationLookups) private var lookups = true
    @AppStorage(AppSettings.altTextGeneration) private var writesAltText = true
    @Environment(\.appleIntelligence) private var intelligence
    @Environment(\.openURL) private var openURL
    @State private var step = Step.initial
    /// True from the photo access tap until the user answers. iOS takes a
    /// moment to build its alert's photo preview, so the button shows it's working.
    @State private var requestingAccess = false
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// A Debug Tools preview: walks through the screens without asking for
    /// access or saving any answer, and calls `onFinish` at the end.
    var preview = false
    var onFinish: (() -> Void)?

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(spacing: 28) {
                    switch step {
                    case .welcome: welcome
                    case .photos: photos
                    case .location: location
                    case .altText: altText
                    case .ready: ready
                    }
                    // At the largest text sizes pinned buttons would leave
                    // no room for the text, so they scroll with it.
                    if dynamicTypeSize.isAccessibilitySize {
                        footer.padding(.bottom, 16)
                    }
                }
                .padding(.horizontal, 24)
                .padding(.top, 72)
                .frame(maxWidth: .infinity)
            }
            .scrollBounceBehavior(.basedOnSize)

            if !dynamicTypeSize.isAccessibilitySize {
                footer
                    .padding(.horizontal, 24)
                    .padding(.bottom, 16)
            }
        }
        .background(Palette.background)
        .animation(reduceMotion ? nil : .default, value: step)
    }

    private var footer: some View {
        VStack(spacing: 12) {
            PageDots(count: Step.allCases.count, current: step.rawValue)
                .padding(.bottom, 8)
            buttons
        }
    }

    // MARK: Steps

    private var welcome: some View {
        VStack(spacing: 28) {
            Header(systemImage: "camera.aperture", title: "ShutterDrop", message: "Turn your photos into Instagram posts that are ready to paste.", large: true)
            VStack(alignment: .leading, spacing: 22) {
                Feature(systemImage: "photo", title: "Fills in the details", message: "Camera, lens, exposure, date and place, read from each photo.")
                Feature(systemImage: "text.below.photo", title: "Helps with alt text", message: "If you'd like, Apple Intelligence describes each photo on your iPhone. Nothing is uploaded.")
                Feature(systemImage: "doc.on.doc", title: "Copy, paste, post", message: "Your post is laid out and one tap away from Instagram.")
            }
        }
    }

    private var photos: some View {
        VStack(spacing: 24) {
            Header(systemImage: "photo.stack", title: "Your Photos", message: "Add photos to the ShutterDrop album in Photos, and they show up in your queue.")
            Checklist(items: [
                ("plus", "Creates the ShutterDrop album if you don't have one"),
                ("info.circle", "Reads each photo's camera details and location"),
                ("minus", "Takes a photo out of the album when you remove it"),
            ])
            Label("Your photos never leave this iPhone.", systemImage: "lock")
                .font(.subheadline)
                .foregroundStyle(Palette.secondaryText)
        }
    }

    private var location: some View {
        VStack(spacing: 24) {
            Header(systemImage: "mappin.and.ellipse", title: "Add Place Names", message: "ShutterDrop can turn a photo's location into a place name for your post.")
            HStack(spacing: 12) {
                Image(systemName: "mappin")
                    .foregroundStyle(Palette.secondaryText)
                Text("20.6° N, 105.2° W \(Text("becomes").foregroundStyle(Palette.secondaryText)) Zona Romántica, Puerto Vallarta, Jal.")
            }
            .padding()
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Palette.surface, in: .rect(cornerRadius: 20))
            Checklist(items: [
                ("arrow.right", "Sends only the photo's location to Apple to look up the name"),
                ("checkmark.circle", "Uses the location already saved in each photo, so no Location Services prompt"),
                ("gearshape", "Change it anytime in Settings › Location Lookups"),
            ])
        }
    }

    private var altText: some View {
        VStack(spacing: 24) {
            Header(systemImage: "text.below.photo", title: "Alt Text", message: "Alt text describes a photo for people who use screen readers. Instagram lets you add it to each post.")
            switch intelligence {
            case .unsupportedDevice:
                Note(text: "This iPhone doesn't support Apple Intelligence, so you'll write alt text yourself. Everything else in ShutterDrop works the same.")
            case .turnedOff:
                Note(text: "Apple Intelligence is turned off on this iPhone. To have ShutterDrop write alt text, turn it on in Settings › Apple Intelligence & Siri. Or write your own; everything else works the same.")
            case .downloading, .ready:
                Checklist(items: [
                    ("sparkles", "Apple Intelligence writes it on this iPhone"),
                    ("lock", "Nothing is uploaded"),
                    ("pencil", "Edit it, or write your own, on any post"),
                ])
                if intelligence == .downloading {
                    Note(text: "Your iPhone is still downloading Apple Intelligence. ShutterDrop starts writing alt text once that's done.")
                }
            }
            if intelligence.isSupported {
                Text("You can change this anytime in Settings.")
                    .font(.footnote)
                    .foregroundStyle(Palette.secondaryText)
            }
        }
    }

    private var ready: some View {
        VStack(spacing: 16) {
            Image(systemName: "checkmark.circle")
                .font(.system(size: 80, weight: .light))
                .foregroundStyle(Palette.accent)
                .padding(.top, 60)
            Text("You're Ready")
                .font(.title.bold())
            Text(intake.library.hasFullAccess
                 ? "Your ShutterDrop album is in Photos. Add photos to it from the Photos app, or tap + to choose some here."
                 : "Tap + to choose photos. To use the ShutterDrop album instead, allow photo access in Settings.")
                .multilineTextAlignment(.center)
                .foregroundStyle(Palette.secondaryText)
        }
    }

    // MARK: Buttons

    @ViewBuilder
    private var buttons: some View {
        switch step {
        case .welcome:
            PrimaryButton("Continue") { step = .photos }
        case .photos:
            PrimaryButton("Allow Photo Access", isWorking: requestingAccess) {
                guard !preview else { step = .location; return }
                requestingAccess = true
                Task {
                    await intake.library.requestAccess()
                    _ = try? await intake.library.album()
                    requestingAccess = false
                    step = .location
                }
            }
            Button("Not Now") { step = .location }
                .frame(minHeight: 44)
                .disabled(requestingAccess)
            Text("Without access, you can still choose photos one at a time with the + button.")
                .font(.footnote)
                .foregroundStyle(Palette.secondaryText)
                .multilineTextAlignment(.center)
        case .location:
            PrimaryButton("Turn On Location Lookups") {
                if !preview { lookups = true }
                step = .altText
            }
            Button("Not Now") {
                if !preview { lookups = false }
                step = .altText
            }
            .frame(minHeight: 44)
        case .altText:
            if intelligence.isSupported {
                PrimaryButton("Write Alt Text for Me") {
                    if !preview { writesAltText = true }
                    step = .ready
                }
                Button("I'll Write My Own") {
                    if !preview { writesAltText = false }
                    step = .ready
                }
                .frame(minHeight: 44)
                if intelligence == .turnedOff {
                    Button("Open Settings") {
                        if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                    }
                    .font(.footnote)
                }
            } else {
                PrimaryButton("Continue") {
                    if !preview { writesAltText = false }
                    step = .ready
                }
            }
        case .ready:
            PrimaryButton("Get Started") {
                guard !preview else { onFinish?(); return }
                onboardingDone = true
                Task { await intake.syncAlbum(in: context) }
            }
        }
    }
}

// MARK: Pieces

private struct Header: View {
    let systemImage: String
    let title: String
    let message: String
    var large = false
    /// About the height of a large title, and grows with Dynamic Type.
    @ScaledMetric(relativeTo: .largeTitle) private var wordmarkHeight: CGFloat = 32

    var body: some View {
        VStack(spacing: 16) {
            if large {
                AppLogo()
                Image(.wordmark)
                    .resizable()
                    .scaledToFit()
                    .frame(height: wordmarkHeight)
                    .accessibilityLabel(title)
                    .accessibilityAddTraits(.isHeader)
            } else {
                Image(systemName: systemImage)
                    .font(.system(size: 40, weight: .light))
                    .foregroundStyle(Palette.accent)
                    .frame(width: 80, height: 80)
                    .background(Palette.accent.opacity(0.16), in: .rect(cornerRadius: 20))
                Text(title)
                    .font(.title.bold())
            }
            Text(message)
                .multilineTextAlignment(.center)
                .foregroundStyle(Palette.secondaryText)
        }
    }
}

private struct Feature: View {
    let systemImage: String
    let title: String
    let message: String

    var body: some View {
        HStack(alignment: .top, spacing: 16) {
            Image(systemName: systemImage)
                .font(.title2)
                .foregroundStyle(Palette.accent)
                .frame(minWidth: 32)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.headline)
                Text(message)
                    .font(.subheadline)
                    .foregroundStyle(Palette.secondaryText)
            }
        }
    }
}

private struct Checklist: View {
    let items: [(String, String)]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(items.enumerated()), id: \.offset) { index, item in
                if index > 0 { Divider().overlay(Palette.raised).padding(.leading, 40) }
                HStack(spacing: 14) {
                    Image(systemName: item.0)
                        .foregroundStyle(Palette.accent)
                        .frame(minWidth: 24)
                    Text(item.1)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(.vertical, 12)
            }
        }
        .padding(.horizontal, 16)
        .background(Palette.surface, in: .rect(cornerRadius: 20))
    }
}

private struct Note: View {
    let text: String

    var body: some View {
        Text(text)
            .foregroundStyle(Palette.sage)
            .padding()
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Palette.surface, in: .rect(cornerRadius: 20))
    }
}

private struct PageDots: View {
    let count: Int
    let current: Int

    var body: some View {
        HStack(spacing: 8) {
            ForEach(0..<count, id: \.self) { index in
                // The current step is wider as well as saffron, so it
                // doesn't rely on colour alone.
                Capsule()
                    .fill(index == current ? Palette.accent : Palette.raised)
                    .frame(width: index == current ? 20 : 8, height: 8)
            }
        }
        .accessibilityElement()
        .accessibilityLabel("Step \(current + 1) of \(count)")
    }
}

struct PrimaryButton: View {
    let title: String
    /// Shows a spinner in place of the title and ignores taps, while the
    /// action waits on something like a system alert.
    var isWorking = false
    let action: () -> Void

    init(_ title: String, isWorking: Bool = false, action: @escaping () -> Void) {
        self.title = title
        self.isWorking = isWorking
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            ZStack {
                Text(title)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .opacity(isWorking ? 0 : 1)
                if isWorking {
                    ProgressView()
                        .tint(Palette.onAccent)
                }
            }
            .font(.headline)
            .frame(maxWidth: .infinity, minHeight: 34)
            .foregroundStyle(Palette.onAccent)
        }
        .allowsHitTesting(!isWorking)
        .accessibilityLabel(title)
        .accessibilityValue(isWorking ? "Waiting" : "")
        .buttonStyle(.borderedProminent)
        .controlSize(.large)
        .buttonBorderShape(.capsule)
    }
}
