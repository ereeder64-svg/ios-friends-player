//
//  PlayShuffleButtons.swift
//  Friends Player
//

import SwiftUI

/// Apple Music-style action row: a shuffle circle, a wide Play pill, and a
/// download circle (plus an optional Add circle for playlists).
struct PlayShuffleButtons: View {
    @Environment(PlaybackEngine.self) private var engine
    @Environment(DownloadManager.self) private var downloads
    let songs: [Song]
    /// When non-nil, an "Add" circle is shown after the download button.
    /// Used by PlaylistDetailView to let the user pick songs from the whole
    /// library.
    var onAdd: (() -> Void)? = nil

    @State private var isBulkDownloading = false
    @State private var confirmBulkDownload = false

    /// Downloading is a single tap, so anything big enough to be a surprise
    /// (e.g. the whole Songs list) asks first.
    private let bulkDownloadConfirmThreshold = 25

    private var currentInScope: Bool {
        guard let current = engine.currentSong else { return false }
        return songs.contains { $0.stableID == current.stableID }
    }

    private var showPause: Bool {
        currentInScope && engine.isPlaying
    }

    private var notDownloadedCount: Int {
        songs.filter { !downloads.downloadedStableIDs.contains($0.stableID) }.count
    }

    var body: some View {
        HStack(spacing: 12) {
            shuffleButton
            playButton
            downloadButton
            if let onAdd {
                Button(action: onAdd) { circleIcon("plus") }
                    .buttonStyle(.bordered)
                    .buttonBorderShape(.circle)
                    .accessibilityLabel("Add Songs")
            }
        }
        .controlSize(.large)
        .confirmationDialog(
            "Download \(notDownloadedCount) songs?",
            isPresented: $confirmBulkDownload,
            titleVisibility: .visible
        ) {
            Button("Download") { startBulkDownload() }
        } message: {
            Text("They'll be saved on this device.")
        }
    }

    private func circleIcon(_ systemName: String) -> some View {
        Image(systemName: systemName)
            .font(.body.weight(.semibold))
            .frame(width: 22, height: 22)
    }

    private var playButton: some View {
        Button {
            if currentInScope {
                engine.togglePlayPause()
            } else {
                Task { await engine.play(songs: songs, startingAt: 0) }
            }
        } label: {
            Label(
                showPause ? "Pause" : "Play",
                systemImage: showPause ? "pause.fill" : "play.fill"
            )
            .font(.headline)
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.borderedProminent)
        .buttonBorderShape(.capsule)
        .disabled(songs.isEmpty)
    }

    @ViewBuilder
    private var shuffleButton: some View {
        if engine.shuffleEnabled {
            Button {
                engine.shuffleEnabled = false
            } label: {
                circleIcon("shuffle")
            }
            .buttonStyle(.borderedProminent)
            .buttonBorderShape(.circle)
            .accessibilityLabel("Shuffle On")
        } else {
            Button {
                if currentInScope {
                    engine.shuffleEnabled = true
                } else {
                    Task { await engine.playShuffled(songs) }
                }
            } label: {
                circleIcon("shuffle")
            }
            .buttonStyle(.bordered)
            .buttonBorderShape(.circle)
            .disabled(songs.isEmpty)
            .accessibilityLabel("Shuffle")
        }
    }

    // One tap downloads everything not yet on the device; once it's all
    // there the button becomes a checkmark (like Music's "added" check)
    // whose menu offers removal, so a stray tap can't wipe downloads.
    @ViewBuilder
    private var downloadButton: some View {
        if isBulkDownloading {
            Button {} label: {
                ProgressView().frame(width: 22, height: 22)
            }
            .buttonStyle(.bordered)
            .buttonBorderShape(.circle)
            .allowsHitTesting(false)
            .accessibilityLabel("Downloading")
        } else if !songs.isEmpty && notDownloadedCount == 0 {
            Menu {
                Button(role: .destructive) {
                    downloads.remove(songs: songs)
                } label: {
                    Label("Remove Downloads", systemImage: "arrow.down.circle.dotted")
                }
            } label: {
                circleIcon("checkmark")
            }
            .buttonStyle(.bordered)
            .buttonBorderShape(.circle)
            .accessibilityLabel("Downloaded")
        } else {
            Button {
                if notDownloadedCount > bulkDownloadConfirmThreshold {
                    confirmBulkDownload = true
                } else {
                    startBulkDownload()
                }
            } label: {
                circleIcon("arrow.down")
            }
            .buttonStyle(.bordered)
            .buttonBorderShape(.circle)
            .disabled(songs.isEmpty)
            .accessibilityLabel("Download")
        }
    }

    private func startBulkDownload() {
        let targets = songs
        isBulkDownloading = true
        Task {
            await downloads.download(songs: targets)
            isBulkDownloading = false
        }
    }
}
