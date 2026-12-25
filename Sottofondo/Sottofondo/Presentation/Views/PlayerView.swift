import SwiftUI

struct MiniPlayerView: View {
    let player: PlayerViewModel
    let onOpen: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Button(action: onOpen) {
                HStack(spacing: 12) {
                    Artwork(url: player.state?.track?.artworkURL, size: 32)
                    if let track = player.state?.track {
                        VStack(alignment: .leading) {
                            Text(track.title).font(.subheadline.weight(.semibold))
                            Text(track.artists).font(.caption).foregroundStyle(.secondary)
                        }
                        .lineLimit(1)
                    } else {
                        Text("nothing_playing").font(.subheadline).foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 0)
                }
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            PlayPauseButton(player: player).font(.title3)
        }
        .padding(.horizontal, 16)
    }
}

struct PlayerView: View {
    let player: PlayerViewModel

    var body: some View {
        VStack(spacing: 24) {
            Artwork(url: player.state?.track?.artworkURL, size: 280)
                .padding(.top, 40)
            VStack(spacing: 4) {
                if let track = player.state?.track {
                    Text(track.title).font(.title2.bold())
                    Text(track.artists).foregroundStyle(.secondary)
                } else {
                    Text("nothing_playing").foregroundStyle(.secondary)
                }
            }
            .lineLimit(2)
            .multilineTextAlignment(.center)

            if let state = player.state, let track = state.track, track.duration > 0 {
                ProgressSlider(state: state, duration: track.duration) { position in
                    Task { await player.seek(to: position) }
                }
                .id(track.uri)
            }

            HStack(spacing: 48) {
                Button("previous_track", systemImage: "backward.fill") {
                    Task { await player.skipToPrevious() }
                }
                PlayPauseButton(player: player).font(.system(size: 52))
                Button("next_track", systemImage: "forward.fill") {
                    Task { await player.skipToNext() }
                }
            }
            .labelStyle(.iconOnly)
            .font(.title)

            Spacer(minLength: 0)
            DeviceMenu(player: player)
            if let uri = player.state?.track?.uri, let url = URL(string: uri) {
                Link("show_in_spotify", destination: url).font(.footnote)
            }
        }
        .padding(24)
        .presentationDragIndicator(.visible)
    }
}

private struct PlayPauseButton: View {
    let player: PlayerViewModel

    var body: some View {
        let isPlaying = player.state?.isPlaying == true
        Button {
            Task { await player.togglePlayback() }
        } label: {
            Image(systemName: isPlaying ? "pause.fill" : "play.fill")
                .contentTransition(.symbolEffect(.replace))
        }
        .accessibilityLabel(isPlaying ? Text("pause") : Text("play"))
    }
}

private struct ProgressSlider: View {
    let state: PlaybackState
    let duration: TimeInterval
    let onSeek: (TimeInterval) -> Void
    /// The position under the finger while dragging.
    @State private var dragPosition: TimeInterval?

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            let position = min(dragPosition ?? state.progress(at: context.date), duration)
            VStack(spacing: 4) {
                Slider(
                    value: Binding(get: { position }, set: { dragPosition = $0 }),
                    in: 0...duration
                ) { isEditing in
                    if !isEditing, let target = dragPosition { onSeek(target) }
                }
                .accessibilityLabel(Text("track_position"))
                .accessibilityValue(Text(format(position)))
                HStack {
                    Text(format(position))
                    Spacer()
                    Text(format(duration))
                }
                .font(.caption.monospacedDigit())
                .foregroundStyle(.secondary)
            }
        }
        // Keep the chosen position until Spotify confirms it with a new state.
        .onChange(of: state) { dragPosition = nil }
    }

    private func format(_ time: TimeInterval) -> String {
        Duration.seconds(time).formatted(.time(pattern: .minuteSecond))
    }
}

private struct DeviceMenu: View {
    let player: PlayerViewModel

    var body: some View {
        Menu {
            ForEach(player.devices) { device in
                Button {
                    Task { await player.transfer(to: device) }
                } label: {
                    if device.isActive {
                        Label(device.name, systemImage: "checkmark")
                    } else {
                        Text(device.name)
                    }
                }
            }
            if player.devices.isEmpty { Text("no_devices") }
        } label: {
            Label {
                if let name = player.state?.deviceName { Text(name) } else { Text("devices") }
            } icon: {
                Image(systemName: "hifispeaker")
            }
        }
        .task { await player.loadDevices() }
    }
}
