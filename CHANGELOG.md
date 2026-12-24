# Changelog

All notable changes to the **daily-client-ios** SDK will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [0.43.0] - 2026-12-24

### Added

- Added `aboutClient` to `ClientSettingsUpdate`, used when joining: a
  key-value map of custom info about your client (e.g. your app's name and
  version) that is included in the call logs for analysis. Max 10 entries;
  keys max 64 characters (a-z, A-Z, 0-9, _, -); values max 256 characters.

### Fixed

- Fix a crash (SIGSEGV) when a participant joined a two-person call while the
  local camera was turned off after having been on.

- Fixed media not recovering after a meeting move or a signalling reconnection
  more than 5 minutes after joining the call.

- Fixed signalling falling back to the previous server, instead of the new one,
  when reconnecting after a meeting move failed.

- Fixed a crash (`EXC_BAD_ACCESS` in `AudioDeviceIOS::OnValidRouteChange()`
  or `OnInterruptionBegin()`) on an audio route change or interruption after
  the last `CallClient` was released. The SDK's audio device was never freed
  and could stay subscribed to audio session notifications after its WebRTC
  thread had been destroyed.

- Fixed a leak of the native audio source of every custom audio track added
  with `addCustomAudioTrack()` or `updateCustomAudioTrack()`.

## [0.42.0] - 2026-11-30

### Fixed

- Fix a deadlock that occurred when reconnecting the signalling channel.
- Fix conflicts with other WebRTC-based SDKs in the same app. The SDK's
  libwebrtc now prefixes its public Objective-C classes (`DailyRTCVideoTrack`
  instead of `RTCVideoTrack`), so they no longer collide with another copy of
  WebRTC.

## [0.41.0] - 2026-10-20

### Added

- Added `startBitrate` to `VideoSendSettings` and `VideoSendSettingsUpdate`, so
  the bitrate the camera and screen video start sending at can be configured.
  It is in bits per second and defaults to 1_000_000, the value previously
  hardcoded.

- Added `adaptiveLayerMaxBitrate` to `VideoSendSettings` and
  `VideoSendSettingsUpdate`, to cap, in bits per second, the bitrate adaptive
  bitrate ramps up to. It never goes below 200000 and can be changed during a
  call; `.fromDefaults` removes it.

- Added `connection` to `ClientSettingsUpdate`, used when joining, with
  `ConnectionSettings.initialReceiveBitrate`: your expected download
  bandwidth, in bits per second. The SFU starts its estimate of what it can
  send you from this value (1000000 by default), which also sets the first
  target bitrate other participants get.

- Added experimental support for `VP9` as a `preferredCodec`. VP8 remains the
  default: VP9 is only used when an application explicitly sets it, and the
  SFU's router offers VP9. It is sent as a single SVC encoding, so the SFU can
  still forward a lower spatial layer to each receiver. Recording and RTMP
  streaming do not support VP9 yet. libwebrtc is now built with VP9
  (`rtc_libvpx_build_vp9`), so VP9 can be both sent and received.

- Added `h265` to `VideoSendSettingsCodecName`, so H.265 can be chosen as the
  `preferredCodec` directly instead of only through the `adaptiveHEVC`
  encodings mode.

- Screen share subscriptions can now be read and changed.
  `MediaSubscriptionSettings` and `MediaSubscriptionSettingsUpdate` carry
  `screenVideo` and `screenAudio`, typed as the new
  `ScreenVideoSubscriptionSettings` and `ScreenAudioSubscriptionSettings`, and
  `setSubscriptionState(_:completion:)` accepts `.screenVideo` and `.screenAudio`.

- `CallClientError` now conforms to `LocalizedError`, so its
  `localizedDescription` says what failed in daily-core's own words, e.g.
  `Recording(Properties(RecordingNotEnabled))`, rather than a generic
  "The operation couldn't be completed".

- `VideoTrack.add(frameConsumer:)` and `remove(frameConsumer:)`, which deliver
  a track's decoded frames to your own code, for rendering a video somewhere
  `VideoView` cannot go, such as a Metal pipeline or a frame processor. Each
  `VideoFrame` carries an NV12 `CVPixelBuffer`, the `rotation` to apply when
  displaying it, and a timestamp. Frames arrive on a WebRTC decoder thread, and
  keep arriving until you remove the consumer or it is deallocated:

  ```swift
  final class FrameReceiver: VideoFrameConsumer {
      func consume(_ frame: VideoFrame) {
          // frame.pixelBuffer, frame.rotation, frame.timeStampNs
      }
  }

  let receiver = FrameReceiver()  // keep a reference: the track holds it weakly
  participant.media?.camera.track?.add(frameConsumer: receiver)
  ```

  You can also use the frames to build Picture in Picture.

- The data models now conform to `Codable`: values such as `Participant` and
  `CallConfiguration` can be encoded, and the `…Update` types decoded, in the
  same JSON the SDK reads.

### Fixed

- Fixed `VideoSendSettingsCodecName` failing to decode publishing settings
  whose `preferredCodec` is `H265`, and its error message calling the value a
  max quality.

- Fixed a potential crash when a joined `CallClient` was deinitialized without
  `leave()` being called first: the call's peer connection and microphone
  stayed alive and could be used after the WebRTC threads had been destroyed.

- Fixed a rare deadlock that could freeze the app while a `CallClient` was
  being deinitialized shortly after another one.

- Fixed a native memory leak that grew with the length of a call, about
  0.7 MB per minute with one published and one subscribed track.

- Deinitializing a `CallClient` no longer blocks the main thread while the call
  is torn down (which can take up to a few seconds for a client released
  mid-call). The teardown now finishes in the background.

- Fixed `maxCamStreams` being dropped from a default streaming layout. Starting
  or updating a recording or live stream with `.default(maxCamStreams:)` sent
  the layout without it, so the stream used the default number of cameras.

- Fixed a custom streaming layout without composition params failing to decode.
  daily-core treats them as optional, so such a layout -- in a recording or live
  stream status, or a settings update -- could not be read.

- Fixed video sent with `preferredCodec` `h265` never reaching other
  participants: the SFU rejected it. H265 is now sent as a single encoding.

- Fixed per-stream bitrates in the network stats (`videoSendBitsPerSecond`,
  `videoRecvBitsPerSecond`) being 1,000 times too small.

- Fixed `videoSendBitsPerSecond`, `sendBitsPerSecond` and the other send-side
  network stats always reading 0: libwebrtc 8010's stats no longer include a
  field the parser required, so all stats for the sending connection were
  discarded.

- Fixed the top simulcast layer not being sent at the start of a call.
  `maxQuality` was passed to libmediasoupclient off by one, so `high` turned
  the high layer off, `medium` turned the medium layer off and `low` had no
  effect. With adaptive layers off, receivers got at most the medium layer
  (360p for a 720p camera) until the camera track was next updated, for
  example by switching or toggling the camera. With adaptive layers on, it
  lasted only until the first adaptive-layer update, a second or two in.

## [0.40.0] - 2026-09-23

### Added

- Added support to automatically start transcription when joining a room if the
  `auto_start_transcription` meeting token property is set, using the room's
  `auto_transcription_settings`.

- Added candidate-pair round-trip time to call metrics, so latency is
  measured consistently, including for receive-only participants.

### Changed

- Upgraded libwebrtc to `branch-heads/8010` (M153). Its vendored media and
  crypto dependencies (ffmpeg, libvpx and BoringSSL among them) are
  substantially newer.

- H.265 calls interoperate with current browsers again. H.265 support now
  comes from libwebrtc itself, matching the H.265 RTP behaviour current browsers
  expect; the implementation we previously back-ported predated it.

- **Breaking:** the minimum supported iOS version is now 14.0. This follows the
  deployment target libwebrtc 8010 is built against.

### Fixed

- Fixed an issue where `videoBitrate` and `audioBitrate` in a meeting token's
  `start_cloud_recording_opts` were ignored, causing recordings started from the
  token to use the default bitrates.

- Fixed `startLiveStream(endpoints: .rtmpURLs(...))` failing with
  "unknown variant rtmpURLs". The SDK now sends the `rtmpUrls` preset tag and
  key that the core expects.

- Fixed multiple memory, thread and file descriptor leaks when creating and
  releasing `CallClient`s.

## [0.39.0] - 2026-07-24

### Added

- Added `StreamingLayout.rawTracksAudioOnly`, the `raw-tracks-audio-only`
  recording layout preset for audio-only raw-tracks recordings.

### Fixed

- Fixed an issue where participants would appear as "guest" in saved transcriptions.

- Fixed an issue where the `raw-tracks-audio-only` recording layout preset in a
  meeting token's `start_cloud_recording_opts` was ignored, causing raw-tracks
  recordings to include video.

## [0.38.0] - 2026-06-18

### Added

- Added `CallClient.initAsync()`, a static async factory that runs the blocking WebRTC/MediaSoup initialization off the
  main thread, keeping the UI responsive during `CallClient` creation.

- Added automatic fallback to `dailywebrtc.com` and `dailywebrtc.net` when `daily.co` authoritative nameservers are
  unreachable, improving connection resilience.

### Changed

- Adaptive Bitrate (ABR) is now enabled by default for camera tracks. It can still be disabled by setting
  `allowAdaptiveLayers` to `false` in the camera `sendSettings`.

### Fixed

- Fixed an issue where SDK resources were not properly cleaned up when all `CallClient` instances were released.

- Fixed an intermittent crash when force-quitting and relaunching the app while the camera was active.

- Fixed panics in signalling reconnect paths when room lookup returns no worker.

- Fixed support for `cloud-audio-only` recording type.

### Performance

- Replaced `ureq` HTTP client with `hyper` + `rustls` (ring backend). Includes connection timeouts, TLS configuration
  reuse, and per-request timing metrics for DNS lookup, TCP connect, and TLS handshake.

- Added per-phase connection timing metrics for WebSocket signalling (DNS lookup, TCP connect, TLS handshake, and
  WebSocket upgrade), complementing the existing HTTP connection timings.

## [0.37.0] - 2026-01-16

### Fixed

- Avoid unnecessary signalling reconnection attempts when `leave()` is called during a network failure.

## [0.35.0] - 2025-10-10

### Fixed

- Fixed an issue which caused occasional audio corruption when sending custom tracks.

## [0.34.0] - 2025-09-17

### Fixed

- Fixed an issue where the application could keep attempting to send messages after the signaling channel was closed preventing the application to finish.


## [0.33.0] - 2025-08-11

- Added new signalling message to report the meeting type.

## [0.32.0] - 2025-07-23

### Added

- New delegate function for receiving network connection status updates.

```swift
  func callClient(
      _ callClient: CallClient,
      networkConnectionStatusUpdated status: NetworkConnectionStatusUpdate
  )
```
### Fixed

- Handle meeting session ID changes which occur once the session has started
- Fixed an issue where invoking `callConfigFor` would always return the `userID` property as `nil`, despite the token
  containing a user ID value.

## [0.31.0] - 2025-05-07

### Added

- Support the new `canReceive` permission, which involves:
  - Adding the `canReceive` permission to:
    - `ParticipantPermissions` (the type in the `Participant` model)
    - `ParticipantPermissionsUpdate` (the type used by `updateRemoteParticipants()`)
  - Showing the proper track state (i.e. `off`, with reason `receivePermission`) when `canReceive`
    permission is lacking for a remote track.
  - Resuming receiving remote tracks when previously-revoked `canReceive` permissions have been
    restored.

- Retrying multiple times to open the signalling channel during the join.

- Alternate websocket URI format to avoid connection issues potentially caused by ISPs.

## [0.30.0] - 2025-03-28

### Fixed

- Fixed issue where the ice servers configured by the user were not being applied when creating the PeerConnection.

## [0.29.0] - 2025-02-28

### Added

- Added support to automatically start a recording when joining a room if the `start_cloud_recording` token property is
  set to `True`.

### Fixed

- Fixed an issue where reconnection would fail if the meeting token was no longer valid.

## [0.28.0] - 2024-12-18

### Added

- Added support for receiving ICE configuration from the SFU.

### Fixed

- Improved meeting move robustness by increasing the number of retries, to account for
  situations where the backend takes longer to complete the move.

## [0.25.0] - 2024-11-04

### Added

- Ability to add, remove and update custom audio tracks, using `CallClient.addCustomAudioTrack()`,
  `CallClient.updateCustomAudioTrack()` and `CallClient.removeCustomAudioTrack()`.

## [0.24.0] - 2024-09-27

### Added

- New delegate function for receiving app messages sent through the REST API.
```swift
  func callClient(_ callClient: CallClient, appMessageFromRestApiAsJson jsonData: Data) {
  }
```

### Deprecated

- Transcription property `tier` has been deprecated. Use `model` instead.
  See https://developers.deepgram.com/docs/model.

### Fixed

- Fixed a logging-related crash (stack overflow) that could occur when rapidly starting and stopping the SDK.
- Fixed an issue where missing fields in the domain/room permission config could cause a connection failure.

## [0.23.0] - 2024-08-21

### Added

- Added `callConfig` field to `CallJoinData`

## [0.22.0] - 2024-07-30

### Added

- Added new metrics that will allow us to better understand the meeting quality.

### Fixed

- Fixed an issue to show the correct state when the mic is muted remotely.
- Fixed an issue with meeting moves that could occur in an exceptional case where, for a short period of time, we didn't receive information about which worker server to connect to.
- Fixed network stats to use `Float64` and `Int64` data types to improve precision.

## [0.21.0] - 2024-06-25

### Added

- Introduced support to send connections to Daily's HTTPS and WebSocket endpoints to a specified proxy server instead.
  ```swift
    callClient?.setProxyUrl("YOUR_PROXY_URL")
  ```

- Introduced support for specifying custom TURN servers rather than only using Daily's default TURN servers.
  ```swift
    self.callClient.set(iceConfig: IceConfig(
        placement: IceConfigPlacement.back,
        iceServers: [
            IceServers(urls: ["stun:stun.l.google.com:19302"])
        ]
    ), completion: nil)
  ```

## [0.20.0] - 2024-05-14

### Added

- Ability to toggle the camera flashlight with `updateInputs()`:
  ```swift
    self.callClient.updateInputs(.set(
        camera: .set(
            settings: .set(
                torch: .set(true),
            )
        )
    ), completion: nil)
  ```

- Ability to set the camera zoom with `updateInputs()`:
  ```swift
    self.callClient.updateInputs(.set(
        camera: .set(
            settings: .set(
                zoom: .set(2.0)
            )
        )
    ), completion: nil)
  ```

- Added convenience methods for setting camera torch and zoom:
  - `CallClient.setCameraZoom()`
  - `CallClient.setCameraTorch()`
  
### Fixed

- Resolved an issue where the videos sent had the wrong orientation when viewed on iOS mobile web.
- Fixed an issue where `joinedAt` value (participant info) could sometimes be zero.

## [0.19.0] - 2024-04-16

### Added

- Added a local audio level observer that provides the audio level for the local participant respecting the specified frequency.
  ```swift
    // Starts the local audio level observer
    self.callClient.startLocalAudioLevelObserver(intervalMs:1000, completion: nil)
    // Stops the local audio level observer
    self.callClient.stopLocalAudioLevelObserver(completion: nil)
    // New CallClientDelegate function
    func callClient(_ callClient: Daily.CallClient, localAudioLevel audioLevel: Float) {
        // audio level for the local participant
    }
  ```
### Fixed

- Fixed issue when calling `updatePublishing()` immediately after `updateInputs()`.

## [0.18.0] - 2024-03-28

### Added

- Introduced support for adaptive bitrate layers. This will improve the visual call quality by utilizing an adaptive bitrate and resolution strategy for the topmost SFU layer.
  ```swift
    self.callClient.updatePublishing(.set(
        camera: .set(
            isPublishing: .set(self.cameraIsPublishing),
            sendSettings: .set(
                allowAdaptiveLayers: .set(true)
            )
        )
    ), completion: nil)
  ```
### Fixed

<!-- for fixed bugs -->

- Fixed issue where `onParticipantUpdated()` didn't reflect the new state of the local participant's screen video
  track, in cases where `leave()` was called while a screen share was active.
- Fixed a crash which could occur randomly during logging. 

## [0.17.0] - 2024-03-07

### Added

- Add support for `audio-only` recording layout preset.
- Add transcription management features:
  - New `CallClient` methods:
    - `startTranscription(withSettings:completion:)` and `startTranscription(withSettings:)`
    - `stopTranscription(completion:)` and `stopTranscription()`
  - New delegate methods:
    - `callClient(_:transcriptionStarted:)`
    - `callClient(_:transcriptionStoppedBy:)`
    - `callClient(_:transcriptionError:)`
- Add `rawResponse` field to `TranscriptionMessage`. It's included if `includeRawResponse` was specified when starting the transcription

### Fixed

- Fixed an issue that could cause join to fail if recording/transcription/live
  stream was started from the REST API.

## [0.16.0] - 2024-02-26

### Added

- Ability to add, remove and update custom tracks, using `CallClient.addCustomVideoTrack()`,
`CallClient.updateCustomVideoTrack()` and `CallClient.removeCustomVideoTrack()`.

### Changed

- More SDK logging now appears in the dashboard.

- In HIPAA mode, the user ID is no longer redacted in dashboard logs if it's a valid UUID.

### Fixed

- Enable Opus FEC to improve audio with network packet loss.
- Fixed nondeterministic failures in sendAppMessage.

## [0.15.0] - 2024-01-31

### Fixed

- Fixed multiple issues which could cause a deadlock during network reconnection.

- Ensure that `updateInputs()` continues to be usable while the network is down.

- Fixed a crash which could occur if the network connection drops soon after joining.

## [0.14.0] - 2023-12-22

### Added

- Allowed to choose the preferred codec.
  ```swift
    self.callClient.updatePublishing(.set(
        camera: .set(
            isPublishing: .set(self.cameraIsPublishing),
            sendSettings: .set(
                preferredCodec: .set(.h264)
            )
        )
    ), completion: nil)
  ```
- Added a remote participant audio level observer that provides the audio level for all remote participants respecting the specified frequency.
  ```swift
    // Starts the remote audio level observer
    self.callClient.startRemoteParticipantsAudioLevelObserver(intervalMs:1000, completion: nil)
    // Stops the remote audio level observer
    self.callClient.stopRemoteParticipantsAudioLevelObserver(completion: nil)
    // New CallClientDelegate function
    func callClient(_ callClient: Daily.CallClient, remoteParticipantsAudioLevel participantsAudioLevel: Daily.KeyedSettings<Daily.ParticipantID, Float>) {
        // audio level for each remote participant
    }
  ```

## [0.13.0] - 2023-12-05

### Added

- Added support to change screen share publish settings.
  ```swift
    self.callClient.updatePublishing(.set(
        screenVideo: .set(
            isPublishing: .set(true),
            sendSettings: .set(
                maxQuality: .set(.low),
                encodings: .set(
                    .config(VideoEncodingSettingsByQualityUpdate(
                        low: .set(
                            maxBitrate: .set(1_200_000),
                            maxFramerate: .set(15),
                            scaleResolutionDownBy: .set(1)
                        )
                    )
                    )
                )
            )
        )
    ), completion: nil)
  ```

## [0.12.0] - 2023-11-20

### Added

- Added support for screen sharing:
  - Note: Screen share for iOS is composed by two parts, broadcast upload extension, and the screen share support inside our SDK.
    In order to start the broadcast upload extension, you should use the native component `RPSystemBroadcastPickerView`.
  - There are two new delegate functions inside `CallClientDelegate`:
    - `callClientDidDetectStartOfSystemBroadcast`: invoked when the broadcast upload extension has started.
    - `callClientDidDetectEndOfSystemBroadcast`: invoked when the broadcast upload extension has stopped.
  - New property `screenVideo` inside `updateInputs`.
    - When enabled, starts a screen share from the local participant.
    - When disabled, stops the local participant current screen share, if there is one.

  ```swift
    func callClientDidDetectStartOfSystemBroadcast(
        _ callClient: CallClient
    ) {
        callClient.updateInputs(
            .set(screenVideo: .set(isEnabled: .set(true))),
            completion: nil
        )
    }

    public func callClientDidDetectEndOfSystemBroadcast(
        _ callClient: CallClient
    ) {
        callClient.updateInputs(
            .set(screenVideo: .set(isEnabled: .set(false))),
            completion: nil
        )
    }
  ```

- Introduced `CameraPreviewView` for use in apps that do not support rotation.
  The `CameraPreviewView.preferred` property can be used to prevent unnecessary
  view recreation in `UIViewRepresentable` implementations in `SwiftUI` apps.

  *Note: Video shown in the `CameraPreviewView` for the user facing camera will
  be mirrored.*

### Changed

- The `VideoView` will now report an undefined `intrinsicContentSize`. Client
  code that was relying on the intrinsic size should instead create explicit
  Auto Layout constraints to manage the size and position of any `VideoView`
  instances. The `videoView(_:didChangeVideoSize:)` method available via
  `VideoViewDelegate` can be used to make any needed constraint updates when the
  size and corresponding aspect ratio of the video changes.

### Fixed

- Fixed a possible crasher that could occur when configuring the `AVAudioSession` without an audio input.

## [0.11.1] - 2023-10-27

### Fixed

- Joining a call where a recording with participant-selection properties specified is ongoing will no longer fail.
- The library's version should now be correctly reported in dashboard logs as 0.11.1.

## [0.11.0] - 2023-10-05

### Fixed

- Video will no longer flicker when muting or unmuting the microphone.
- The green camera use light will now disappear when muting the camera.
- Temporary network interruptions will now be handled properly and reconnected.
- Audio device selection issues:
    - When the preferred audio device is no longer available, it will now fall back to our default behavior for audio device selection.
    - Fixed issue where in some scenarios it was changing to use Earpiece without the user having requested it.

## [0.10.1] - 2023-09-12

### Fixed

- Update video track management in UserMedia, to cache previously-held video tracks and fix an issue where updating other parts of media state could cause video to flicker.
- Fixed an issue with the SDK's self-reported version.

## [0.10.0] - 2023-09-08

### Added

- Async methods have been added to the `CallClient` for all methods that
  previously accepted a completion handler.

  *note: Completion blocks are now required, so errors that need to be handled
  will be obvious. Calls to methods that accept a completion handler will need
  to be updated to pass `nil` in cases where `nil` was previously being supplied
  by a default value.*

- Renamed the following `CallClient` methods:

  - `set(username:)` to `setUsername(_:)`
  - `set(preferredAudioDevice:)` to `setPreferredAudioDevice(_:)`

- Added a new field `inputsEnabled` in the argument to the method `updateRemoteParticipants(_:completion:)`, allowing participant admins to remote-mute others, and meeting owners to remote-mute or -unmute others.

  ```swift
  public struct RemoteParticipantUpdate {
    /// A desired update to a remote participant's input enabled states.
    public var inputsEnabled: RemoteInputsEnabledUpdate?

    // ...
  }

  /// A desired update to a remote participant's input enabled states.
  public struct RemoteInputsEnabledUpdate {
    /// Whether to mute or unmute a remote participant's microphone.
    public var microphone: Bool?

    /// Whether to mute or unmute a remote participant's camera.
    public var camera: Bool?

    // ...
  }
  ```

### Changed

- Publishing mode `iOSOptimized` introduced in 0.9.0 has been renamed to `adaptiveHEVC`.

## [0.9.0] - 2023-07-27

### Added

<!-- for new functionality -->

- Associated value (`DefaultStreamingLayout`) for `StreamingLayout.default`:

  ```swift
  enum StreamingLayout {
      case `default`(DefaultStreamingLayout)

      // ...
  }
  ```

- Variant `.staged` in `enum SubscriptionState`:

  ```swift
  enum SubscriptionState {
      /// The track has been staged and has made preparations to subscribe to data quickly.
      case staged

      // ...
  }
  ```

- Added a new publishing mode called `iOSOptimized`. When enabling the `iOSOptimized` mode
  for a call, your daily-ios client will send both a high quality HEVC (also known as H.265)
  encoded video stream and a medium and low quality H.264 encoded video stream.

  ```swift
  call.updatePublishing(.set(
    camera: .set(
      isPublishing: .set(true),
      sendSettings: .set(
        maxQuality: .set(.high),
        encodings: .set(.mode(.iOSOptimized))
      )
    )
  ))
  ```

- Added a new property called `canAdmin` to the `permissions` field that's part of the
  `updatePermissions()` method. `canAdmin` can be used to dynamically change permissions
  for participants from within a call. Admins have the ability to manage participants
  in a call or manage transcriptions.

### Changed

<!-- for changed functionality -->

- Renamed `CustomStreamingCompositionParamId` to `CustomStreamingCompositionParamID`
- Renamed `CustomStreamingSessionAssetId` to `CustomStreamingSessionAssetID`
- Renamed `MediaStreamTrackId` to `MediaStreamTrackID`
- Renamed `ParticipantId` to `ParticipantID`
- Renamed `RecordingId` to `RecordingID`
- Renamed `RequestId` to `RequestID`
- Renamed `SessionId` to `SessionID`
- Renamed `StreamCompositionId` to `StreamCompositionID`
- Renamed `StreamId` to `StreamID`
- Renamed properties with the following acronyms to use consistent casing
  - `id…`, `…ID`
  - `url…`, `…URL`
  - `rtmp…`, `…RTMP`

### Fixed

<!-- for fixed bugs -->

- Fixed a crash that could occur during the de-initialization of a call client.
- Documentation for default value of `VideoSendSettingsUpdate.encodings`.
- Fixed a couple of bugs that could cause JSON decoding errors to be thrown.

## [0.8.0] - 2023-05-10

### Added

<!-- for new functionality -->

- Methods `init?(uuidString:)` and `var uuidString: String` on `struct ParticipantId`:

  ```swift
  struct ParticipantId {
    /// The string representation of the ID.
    var uuidString: String

    /// Creates an ID from a UUID in its string-representation.
    init?(uuidString: String)

    // ...
  }
  ```

- Methods `init?(uuidString:)` and `var uuidString: String` on `struct RecordingId`:

  ```swift
  struct RecordingId {
    /// The string representation of the ID.
    var uuidString: String

    /// Creates an ID from a UUID in its string-representation.
    init?(uuidString: String)

    // ...
  }
  ```

- Methods `init?(uuidString:)` and `var uuidString: String` on `struct SessionId`:

  ```swift
  struct SessionId {
    /// The string representation of the ID.
    var uuidString: String

    /// Creates an ID from a UUID in its string-representation.
    init?(uuidString: String)

    // ...
  }
  ```

- Methods `init?(uuidString:)` and `var uuidString: String` on `struct StreamId`:

  ```swift
  struct StreamId {
    /// The string representation of the ID.
    var uuidString: String

    /// Creates an ID from a UUID in its string-representation.
    init?(uuidString: String)

    // ...
  }
  ```

- Method `updateSubscriptions(forParticipants:completion:)` on `class CallClient`:

  ```swift
  /// Configure how (or if) to subscribe to remote media tracks.
  ///
  /// A variant of `updateSubscriptions(forParticipants:participantsWithProfiles:completion:)`
  /// with the `participantsWithProfiles:` argument omitted.
  func updateSubscriptions(
      forParticipants subscriptionsById: Update<SubscriptionSettingsUpdatesById>,
      completion: ((Result<SubscriptionSettingsById, CallClientError>) -> Void)? = nil
  )
  ```

  - Method `updateSubscriptions(participantsWithProfiles:completion:)` on `class CallClient`:

  ```swift
  /// Configure how (or if) to subscribe to remote media tracks.
  ///
  /// A variant of `updateSubscriptions(forParticipants:participantsWithProfiles:completion:)`
  /// with the `forParticipants:` argument omitted.
  func updateSubscriptions(
      forParticipantsWithProfiles subscriptionsByProfile: Update<SubscriptionSettingsUpdatesByProfile>,
      completion: ((Result<SubscriptionSettingsById, CallClientError>) -> Void)? = nil
  )
  ```

### Changed

<!-- for changed functionality -->

- Converted `MediaType` into `InboundMediaType` and `OutboundMediaType`:

  ```swift
  public enum InboundMediaType {
      static public var standardTypes: [InboundMediaType] {
          return [.audio, .video, .screenAudio, .screenVideo]
      }

      case audio
      case video
      case screenAudio
      case screenVideo
      case customAudio(CustomTrackName)
      case customVideo(CustomTrackName)
  }

  public enum OutboundMediaType {
      case microphone
      case camera
  }
  ```

- Made properties of `struct PreconfiguredEndpoints` mutable:

  - `var preconfiguredEndpoints: [String]`

- Made properties of `struct RtmpUrlEndpoints` mutable:

  - `var rtmpUrls: [URL]`

- Made properties of `struct LiveStreamingSettings` mutable:

  - `var audio: AudioStreamingSettings?`
  - `var video: VideoStreamingSettings?`
  - `var layout: StreamingLayout?`
  - `var maxDuration: TimeInterval?`

- Made properties of `struct DefaultStreamingLayout` mutable:

  - `var maxCamStreams: Int?`

- Made properties of `struct SingleParticipantStreamingLayout` mutable:

  - `var sessionId: ParticipantId`

- Made properties of `struct SingleParticipantStreamingLayout` mutable:

  - `var sessionId: ParticipantId`

- Made properties of `struct PortraitStreamingLayout` mutable:

  - `var variant: PortraitStreamingLayoutVariant`
  - `var maxCamStreams: Int?`

- Made properties of `struct CustomStreamingLayout` mutable:

  - `var compositionId: StreamCompositionId`
  - `var compositionParams: CustomStreamingCompositionParams`
  - `var sessionAssets: CustomStreamingSessionAssets?`

- Made properties of `struct AudioStreamingSettings` mutable:

  - `var bitrate: Int?`

- Made properties of `struct VideoStreamingSettings` mutable:

  - `var width: Int?`
  - `var height: Int?`
  - `var fps: Double?`
  - `var bitrate: Int?`
  - `var backgroundColor: String?`

- Made properties of `struct StreamingSettings` mutable:

  - `var video: VideoStreamingSettings?`
  - `var layout: StreamingLayout?`

- Made `class CallClient` conform to `protocol ObservableObject`.

### Fixed

<!-- for fixed bugs -->

- Fixed a possible crash when joining a call without a call configuration.

## [0.7.0] - 2023-03-01

### Added

- Type `struct SessionId`:

  ```swift
  /// A call session's unique ID.
  struct SessionId: Equatable, Hashable {
      /// The internal UUID representation.
      let uuid: UUID

      init(uuid: UUID)
  }
  ```

- Method `callClient(_:callConfigurationUpdated:)` on `protocol CallClientDelegate`:

  ```swift
  protocol CallClientDelegate {
      /// The call's configuration has changed.
      func callClient(
          _ callClient: CallClient,
          callConfigurationUpdated callConfiguration: CallConfiguration?
      )

      // ...
  }
  ```

- Method `callClient(_:networkStatsUpdated:)` on `protocol CallClientDelegate`:

  ```swift
  protocol CallClientDelegate {
      /// The call's network stats have changed.
      func callClient(
          _ callClient: CallClient,
          networkStatsUpdated networkStats: NetworkStats
      )

      // ...
  }
  ```

- Method `callClient(_:participantCountsUpdated:)` on `protocol CallClientDelegate`:

  ```swift
  protocol CallClientDelegate {
      /// The number of participants has changed.
      func callClient(
          _ callClient: CallClient,
          participantCountsUpdated participantCounts: ParticipantCounts
      )

      // ...
  }
  ```

- Conformance of type `class AudioTrack` to `protocol ObservableObject`, allowing for observation of its `id` and `isEnabled` properties.

- Conformance of type `class VideoTrack` to `protocol ObservableObject`, allowing for observation of its `id` and `isEnabled` properties.

- Conformance of type `class AudioTrack` to `protocol Equatable`, based on the identity of the underlying WebRTC media track.

- Conformance of type `class VideoTrack` to `protocol Equatable`, based on the identity of the underlying WebRTC media track.

- Method `set(camera:microphone:)` on `enum Update<InputSettingsUpdate>`:

  ```swift
  extension Update
  where
      Value == InputSettingsUpdate
  {
     static func set(
        camera: Update<CameraInputSettingsUpdate>? = nil,
        microphone: Update<MicrophoneInputSettingsUpdate>? = nil
    ) -> Self

    // ...
  }
  ```

- Method `set(isEnabled:settings:)` on `enum Update<CameraInputSettingsUpdate>`:

  ```swift
  extension Update
  where
      Value == CameraInputSettingsUpdate
  {
     static func set(
        isEnabled: Update<Bool>? = nil,
        settings: Update<VideoMediaTrackSettingsUpdate>? = nil
    ) -> Self

    // ...
  }
  ```

- Method `set(isEnabled:settings:)` on `enum Update<MicrophoneInputSettingsUpdate>`:

  ```swift
  extension Update
  where
      Value == MicrophoneInputSettingsUpdate
  {
     static func set(
        isEnabled: Update<Bool>? = nil,
        settings: Update<AudioMediaTrackSettingsUpdate>? = nil
    ) -> Self

    // ...
  }
  ```

- Method `set(camera:microphone:)` on `enum Update<AudioMediaTrackSettingsUpdate>`:

  ```swift
  extension Update
  where
      Value == AudioMediaTrackSettingsUpdate
  {
     static func set(
        deviceId: Update<MediaTrackDeviceId>? = nil
    ) -> Self

    // ...
  }
  ```

- Method `set(deviceId:width:height:frameRate:facingMode:)` on `enum Update<VideoMediaTrackSettingsUpdate>`:

  ```swift
  extension Update
  where
      Value == VideoMediaTrackSettingsUpdate
  {
     static func set(
        deviceId: Update<MediaTrackDeviceId>? = nil,
        width: Update<MediaTrackWidth>? = nil,
        height: Update<MediaTrackHeight>? = nil,
        frameRate: Update<MediaTrackFrameRate>? = nil,
        facingMode: Update<MediaTrackFacingMode>? = nil
    ) -> Self

    // ...
  }
  ```

- Method `set(channelConfig:bitrate:)` on `enum Update<AudioSendSettingsConfigUpdate>`:

  ```swift
  extension Update
  where
      Value == AudioSendSettingsConfigUpdate
  {
     static func set(
        channelConfig: Update<AudioSendSettingsChannelConfig>? = nil,
        bitrate: Update<UInt32>? = nil
    ) -> Self

    // ...
  }
  ```

- Method `set(camera:microphone:)` on `enum Update<PublishingSettingsUpdate>`:

  ```swift
  extension Update
  where
      Value == PublishingSettingsUpdate
  {
     static func set(
        camera: Update<CameraPublishingSettingsUpdate>? = nil,
        microphone: Update<MicrophonePublishingSettingsUpdate>? = nil
    ) -> Self

    // ...
  }
  ```

- Method `set(isPublishing:sendSettings:)` on `enum Update<CameraPublishingSettingsUpdate>`:

  ```swift
  extension Update
  where
      Value == CameraPublishingSettingsUpdate
  {
     static func set(
        isPublishing: Update<Bool>? = nil,
        sendSettings: Update<VideoSendSettingsUpdate>? = nil
    ) -> Self

    // ...
  }
  ```

- Method `set(isPublishing:sendSettings:)` on `enum Update<MicrophonePublishingSettingsUpdate>`:

  ```swift
  extension Update
  where
      Value == MicrophonePublishingSettingsUpdate
  {
     static func set(
        isPublishing: Update<Bool>? = nil,
        sendSettings: Update<AudioSendSettingsUpdate>? = nil
    ) -> Self

    // ...
  }
  ```

- Method `set(camera:microphone:)` on `enum Update<MediaSubscriptionSettingsUpdate>`:

  ```swift
  extension Update
  where
      Value == MediaSubscriptionSettingsUpdate
  {
     static func set(
        camera: Update<CameraSubscriptionSettingsUpdate>? = nil,
        microphone: Update<MicrophoneSubscriptionSettingsUpdate>? = nil
    ) -> Self

    // ...
  }
  ```

- Method `set(subscriptionState:receiveSettings:)` on `enum Update<CameraSubscriptionSettingsUpdate>`:

  ```swift
  extension Update
  where
      Value == CameraSubscriptionSettingsUpdate
  {
     static func set(
        subscriptionState: Update<SubscriptionState>? = nil,
        receiveSettings: Update<VideoReceiveSettingsUpdate>? = nil
    ) -> Self

    // ...
  }
  ```

- Method `set(subscriptionState:)` on `enum Update<CameraSubscriptionSettingsUpdate>`:

  ```swift
  extension Update
  where
      Value == MicrophoneSubscriptionSettingsUpdate
  {
     static func set(
        subscriptionState: Update<SubscriptionState>? = nil
    ) -> Self

    // ...
  }
  ```

- Method `set(profile:media:)` on `enum Update<SubscriptionSettingsUpdate>`:

  ```swift
  extension Update
  where
      Value == SubscriptionSettingsUpdate
  {
     static func set(
        profile: Update<SubscriptionProfile>? = nil,
        media: Update<MediaSubscriptionSettingsUpdate>? = nil
    ) -> Self

    // ...
  }
  ```

- Method `set(profile:media:)` on `enum Update<VideoReceiveSettingsUpdate>`:

  ```swift
  extension Update
  where
      Value == VideoReceiveSettingsUpdate
  {
     static func set(
        maxQuality: Update<VideoReceiveSettingsMaxQuality>? = nil
    ) -> Self

    // ...
  }
  ```

- Method `set(maxBitrate:maxFramerate:scaleResolutionDownBy:)` on `enum Update<VideoEncodingSettingsUpdate>`:

  ```swift
  extension Update
  where
      Value == VideoEncodingSettingsUpdate
  {
     static func set(
        maxBitrate: Update<UInt32>? = nil,
        maxFramerate: Update<Float64>? = nil,
        scaleResolutionDownBy: Update<Float64>? = nil
    ) -> Self

    // ...
  }
  ```

- Method `set(low:medium:high:)` on `enum Update<VideoEncodingSettingsByQualityUpdate>`:

  ```swift
  extension Update
  where
      Value == VideoEncodingSettingsByQualityUpdate
  {
     static func set(
        low: Update<VideoEncodingSettingsUpdate>? = nil,
        medium: Update<VideoEncodingSettingsUpdate>? = nil,
        high: Update<VideoEncodingSettingsUpdate>? = nil
    ) -> Self

    // ...
  }
  ```

- Method `set(maxQuality:encodings:)` on `enum Update<VideoSendSettingsUpdate>`:

  ```swift
  extension Update
  where
      Value == VideoSendSettingsUpdate
  {
     static func set(
        maxQuality: Update<VideoSendSettingsMaxQuality>? = nil,
        encodings: Update<VideoEncodingSettingsByQualityUpdate>? = nil
    ) -> Self

    // ...
  }
  ```

- Type `struct PreconfiguredEndpoints`:

  ```swift
  /// A list of preconfigured endpoints for a live stream.
  struct PreconfiguredEndpoints: Encodable {
      /// Preconfigured endpoint names.
      let preconfiguredEndpoints: [String]

      init(preconfiguredEndpoints: [String])
  }
  ```

- Type `struct RtmpUrlEndpoints`:

  ```swift
  /// A list of RTMP endpoints for a live stream.
  struct RtmpUrlEndpoints: Encodable, ExpressibleByArrayLiteral {
      /// RTMP endpoint urls.
      let rtmpUrls: [URL]

      init(rtmpUrls: [URL])
  }
  ```

- Type `struct LiveStreamEndpoints`:

  ```swift
  /// A list of endpoints for a live stream.
  enum LiveStreamEndpoints: Encodable {
      /// Preconfigured endpoints.
      case preconfigured(PreconfiguredEndpoints)

      /// RTMP endpoints.
      case rtmpUrls(RtmpUrlEndpoints)
  }
  ```

- Type `struct AudioStreamingSettings`:

  ```swift
  /// A stream's audio settings.
  struct AudioStreamingSettings: Encodable {
      /// A stream's bitrate in bits/s.
      let bitrate: Int?

      init(bitrate: Int? = nil)
  }
  ```

- Type `struct LiveStreamingSettings`:

  ```swift
  /// A stream's settings.
  struct LiveStreamingSettings: Encodable {
      let audio: AudioStreamingSettings?
      let video: VideoStreamingSettings?
      let layout: StreamingLayout?
      let maxDuration: TimeInterval?

      init(
          audio: AudioStreamingSettings? = nil,
          video: VideoStreamingSettings? = nil,
          layout: StreamingLayout? = nil,
          maxDuration: TimeInterval? = nil
      )
  }
  ```

- Methods on `class CallClient` for starting, updating and stopping live-streams:

  ```swift
  class CallClient {
      /// Start a new live-stream, if possible.
      func startLiveStream(
          endpoints: LiveStreamEndpoints,
          streamingSettings: StreamingSettings? = nil,
          streamId: StreamId? = nil,
          forceNew: Bool? = nil,
          completion: ((Result<StreamId, CallClientError>) -> Void)? = nil
      )

      /// Updates an ongoing live-stream.
      func updateLiveStream(
          streamingSettings: StreamingSettingsUpdate,
          streamId: StreamId? = nil,
          completion: ((Result<(), CallClientError>) -> Void)? = nil
      )

      /// Stops an ongoing live-stream.
      func stopLiveStream(
          streamId: StreamId? = nil,
          completion: ((Result<(), CallClientError>) -> Void)? = nil
      )

      // ...
  }
  ```

- Methods on `protocol CallClientDelegate` for starting, updating and stopping live-streams:

  ```swift
  class CallClientDelegate {
      /// A live-stream was started.
      func callClient(
          _ callClient: CallClient,
          liveStreamStartedWithStatus status: LiveStreamStatus
      )

      /// A live-stream was stopped.
      func callClient(
          _ callClient: CallClient,
          liveStreamStoppedForStreamWithId streamId: StreamId
      )

      /// A live-stream error has occurred.
      func callClient(
          _ callClient: CallClient,
          liveStreamError error: String,
          forStreamWithId streamId: StreamId
      )

      /// A live-stream warning has occurred.
      func callClient(
          _ callClient: CallClient,
          liveStreamWarning warning: String,
          forStreamWithId streamId: StreamId
      )

      // ...
  }
  ```

- Methods on `class CallClient` for starting, updating and stopping recordings:

  ```swift
  class CallClient {
      /// Start a new recording, if possible.
      func startRecording(
          streamingSetting: StreamingSettings? = nil,
          streamId: StreamId? = nil,
          forceNew: Bool? = nil,
          completion: ((Result<StreamId, CallClientError>) -> Void)? = nil
      )

      /// Updates an ongoing recording.
      func updateRecording(
          streamingSettings: StreamingSettings,
          streamId: StreamId? = nil,
          completion: ((Result<(), CallClientError>) -> Void)? = nil
      )

      /// Stops an ongoing recording.
      func stopRecording(
          streamId: StreamId? = nil,
          completion: ((Result<(), CallClientError>) -> Void)? = nil
      )

      // ...
  }
  ```

- Methods on `protocol CallClientDelegate` for starting, updating and stopping recordings:

  ```swift
  class CallClient {
      /// A recording was started.
      func callClient(
          _ callClient: CallClient,
          recordingStartedWithStatus status: RecordingStatus
      )

      /// A recording was stopped.
      func callClient(
          _ callClient: CallClient,
          recordingStoppedForStreamWithId streamId: StreamId
      )

      /// A recording error has occurred.
      func callClient(
          _ callClient: CallClient,
          recordingError error: String,
          forStreamWithId streamId: StreamId
      )

      // ...
  }
  ```

- Type `struct StreamId`:

  ```swift
  /// A stream's unique ID.
  struct StreamId: Equatable, Hashable, CustomStringConvertible, ExpressibleByStringLiteral {
      let uuid: UUID

      init(uuid: UUID)
  }
  ```

  - Type `struct RecordingId`:

  ```swift
  /// A recording's unique ID.
  struct RecordingId: Equatable, Hashable, CustomStringConvertible, ExpressibleByStringLiteral {
      let uuid: UUID

      init(uuid: UUID)
  }
  ```

- Type `struct StreamCompositionId`:

  ```swift
  /// A recording's unique ID.
  struct StreamCompositionId: Equatable, Hashable, CustomStringConvertible, ExpressibleByStringLiteral {
      let stringValue: String

      init(stringValue: String)
  }
  ```

- Type `struct CustomStreamingCompositionParamId`:

  ```swift
  /// A composition param's unique ID.
  struct CustomStreamingCompositionParamId: Equatable, Hashable, CustomStringConvertible, ExpressibleByStringLiteral {
      let stringValue: String

      init(stringValue: String)
  }
  ```

- Type `struct CustomStreamingSessionAssetId`:

  ```swift
  /// A composition asset's unique ID.
  struct CustomStreamingSessionAssetId: Equatable, Hashable, CustomStringConvertible, ExpressibleByStringLiteral {
      let stringValue: String

      init(stringValue: String)
  }
  ```

- Type `struct DefaultStreamingLayout`:

  ```swift
  /// A stream's default layout.
  struct DefaultStreamingLayout {
      let maxCamStreams: Int?
  }
  ```

- Type `struct SingleParticipantStreamingLayout`:

  ```swift
  /// A stream's single-participant layout.
  struct SingleParticipantStreamingLayout {
      let sessionId: ParticipantId
  }
  ```

- Type `struct StreamingSettingsUpdate`:

  ```swift
  enum PortraitStreamingLayoutVariant: String {
      case vertical
      case inset
  }
  ```

- Type `struct PortraitStreamingLayout`:

  ```swift
  /// A stream's portrait layout.
  struct PortraitStreamingLayout {
      let variant: PortraitStreamingLayoutVariant
      let maxCamStreams: Int?
  }
  ```

- Type `enum CustomStreamingCompositionParam`:

  ```swift
  /// A stream's custom layout composition param.
  enum CustomStreamingCompositionParam {
      case boolean(Bool)
      case float(Double)
      case integer(Int)
      case string(String)
  }
  ```

- Type `typealias CustomStreamingCompositionParams`:

  ```swift
  /// A stream's custom layout composition params.
  typealias CustomStreamingCompositionParams = KeyedSettings<CustomStreamingCompositionParamId, CustomStreamingCompositionParam>
  ```

- Type `typealias CustomStreamingSessionAssets`:

  ```swift
  /// A stream's custom layout session assets.
  typealias CustomStreamingSessionAssets = KeyedSettings<CustomStreamingSessionAssetId, URL>
  ```

- Type `struct CustomStreamingLayout`:

  ```swift
  /// A stream's custom layout.
  struct CustomStreamingLayout {
      let compositionId: StreamCompositionId
      let compositionParams: CustomStreamingCompositionParams
      let sessionAssets: CustomStreamingSessionAssets?
  }
  ```

- Type `struct VideoStreamingSettings`:

  ```swift
  /// A stream's video settings.
  struct VideoStreamingSettings {
      let width: Int?
      let height: Int?
      let fps: Double?
      let backgroundColor: String?
  }
  ```

- Type `enum StreamingLayout`:

  ```swift
  /// A stream's layout.
  enum StreamingLayout {
      case `default`
      case singleParticipant(SingleParticipantStreamingLayout)
      case activeParticipant
      case portrait(PortraitStreamingLayout)
      case custom(CustomStreamingLayout)
  }
  ```

- Type `struct StreamingSettingsUpdate`:

  ```swift
  /// A stream's settings.
  struct StreamingSettings {
      let video: VideoStreamingSettings?
      let layout: StreamingLayout?
  }
  ```

- Type `struct StreamingSettingsUpdate`:

  ```swift
  /// A stream's settings update.
  struct StreamingSettingsUpdate {
      let layout: StreamingLayout?
  }
  ```

  ```swift
  struct RecordingStatus: Equatable {
      let streamId: StreamId
      let recordingId: RecordingId
      let startedBy: ParticipantId?
      let layout: StreamingLayout?
  }
  ```

- Method `sendAppMessage(_:recipient:completion:)` on `class CallClient`:

  ```swift
  class CallClient {
      /// Sends an App Message.
      ///
      /// `appMessage` should be a valid JSON-encoded value, at most 4kB in length.
      ///
      /// `recipient` is used to determine who receives the message. You can either send the App Message to the entire room using
      /// `.all`, or a single participant with `.participant(participant_id)`.
      ///
      ///  Because this method uses a legacy FFI call, there is no way to tell if your `sendAppMessage` call resulted with an error.
      func sendAppMessage(
          json jsonData: Data,
          to recipient: AppMessageRecipient,
          completion: ((Result<(), CallClientError>) -> Void)? = nil
      )

      // ...
  }
  ```

- Method `callClient(_:appMessage:from:)` on `protocol CallClientDelegate`:

  ```swift
  protocol CallClientDelegate {
      /// An App Message was received.
      func callClient(
          _ callClient: CallClient,
          appMessageAsJson jsonData: Data,
          from participantId: ParticipantId
      )

      // ...
  }
  ```

- Method `callConfigFor(url:token:completion:)` on `class CallClient`:

  ```swift
  class CallClient {
      func callConfigFor(
          url: URL,
          token: MeetingToken?,
          completion: ((Result<CallConfiguration, CallClientError>) -> Void)? = nil
      )

      // ...
  }
  ```

- Property `callConfiguration` on `class CallClient`:

  ```swift
  class CallClient {
      /// The current call configuration, if any.
      @Published
      private(set) var callConfiguration: CallConfiguration?

      // ...
  }
  ```

- Convenience methods `setInput[s]Enabled(…)` on `class CallClient`:

  ```swift
  class CallClient {
      /// Enable or disable a media input device, like a camera or microphone.
      ///
      /// - Example: enable camera input.
      ///
      ///   ```
      ///   call.setInputEnabled(.camera, true)
      ///   ```
      ///
      /// For more advanced input settings, see `updateInputs()`.
      func setInputEnabled(
          _ mediaType: MediaType,
          _ isEnabled: Bool,
          completion: ((Result<(), CallClientError>) -> Void)? = nil
      )

      /// Enable or disable media input devices, like a camera and/or microphone.
      ///
      /// - Example: enable camera input and disable microphone input.
      ///
      ///   ```
      ///   call.setInputsEnabled([
      ///       .camera: true,
      ///       .microphone: false
      ///   ])
      ///   ```
      ///
      /// For more advanced input settings, see `updateInputs()`.
      func setInputsEnabled(
          _ mediaTypeToIsEnabled: [MediaType: Bool],
          completion: ((Result<(), CallClientError>) -> Void)? = nil
      )

      // ...
  }
  ```

- Convenience methods `setIsPublishing(…)` on `class CallClient`:

  ```swift
  class CallClient {
      /// Publish or unpublish a media track, like a camera or microphone track.
      ///
      /// - Example: publish the camera track.
      ///
      ///   ```
      ///   call.setIsPublishing(.camera, true)
      ///   ```
      ///
      /// For more advanced publishing settings, see `updatePublishing()`.
      func setIsPublishing(
          _ mediaType: MediaType,
          _ isPublishing: Bool,
          completion: ((Result<(), CallClientError>) -> Void)? = nil
      )

      /// Publish or unpublish media tracks, like a camera and/or microphone track.
      ///
      /// - Example: publish the camera track and unpublish the microphone track.
      ///
      ///   ```
      ///   call.setIsPublishing([
      ///       .camera: true,
      ///       .microphone: false
      ///   ])
      ///   ```
      ///
      /// For more advanced publishing settings, see `updatePublishing()`.
      func setIsPublishing(
          _ mediaTypeToIsPublishing: [MediaType: Bool],
          completion: ((Result<(), CallClientError>) -> Void)? = nil
      )

      // ...
  }
  ```

- Convenience methods `setSubscriptionState(…)` on `class CallClient`:

  ```swift
  class CallClient {
      /// Start or stop subscribing to all of a remote participant's tracks.
      ///
      /// - Example: subscribe to a remote participant's tracks.
      ///
      ///   ```
      ///   call.setSubscriptionState(for: participantId, .subscribed)
      ///   ```
      ///
      /// For more advanced subscription settings, see `updateSubscriptions()`.
      func setSubscriptionState(
          for participantId: ParticipantId,
          _ state: SubscriptionState,
          completion: ((Result<(), CallClientError>) -> Void)? = nil
      )

      /// Start or stop subscribing to specific tracks from a remote participant.
      ///
      /// - Example: subscribe to a remote participant's camera track and unsubscribe from their microphone track.
      ///
      ///   ```
      ///   call.setSubscriptionState(for: participantId, [
      ///       .camera: .subscribed,
      ///       .microphone: .unsubscribed
      ///   ])
      ///   ```
      ///
      /// For more advanced subscription settings, see `updateSubscriptions()`.
      func setSubscriptionState(
          for participantId: ParticipantId,
          _ mediaTypeToState: [MediaType: SubscriptionState],
          completion: ((Result<(), CallClientError>) -> Void)? = nil
      )

      /// Start or stop subscribing to all tracks from specific remote participants.
      ///
      /// - Example: subscribe to a remote participant's tracks, and stop subscribing to another remote participant's tracks.
      ///
      ///   ```
      ///   call.setSubscriptionState([
      ///       participantId1: .subscribed,
      ///       participantId2: .unsubscribed
      ///   ])
      ///   ```
      ///
      /// For more advanced subscription settings, see `updateSubscriptions()`.
      func setSubscriptionState(
          _ participantIdToState: [ParticipantId: SubscriptionState],
          completion: ((Result<(), CallClientError>) -> Void)? = nil
      )

      /// Start or stop subscribing to specific tracks from specific remote participants.
      ///
      /// - Example: subscribe to two remote participant's camera tracks, and stop subscribing to their microphone tracks.
      ///
      ///   ```
      ///   call.setSubscriptionState([
      ///       participantId1: [
      ///           .camera: .subscribed,
      ///           .microphone: .unsubscribed
      ///       ],
      ///       participantId2: [
      ///           .camera: .subscribed,
      ///           .microphone: .unsubscribed
      ///       ]
      ///   ])
      ///   ```
      ///
      /// For more advanced subscription settings, see `updateSubscriptions()`.
      func setSubscriptionState(
          _ participantIdToMediaTypeToState: [ParticipantId: [MediaType: SubscriptionState],
          completion: ((Result<(), CallClientError>) -> Void)? = nil
      )

      // ...
  }
  ```

- Convenience methods `setSubscriptionProfile(…)` on `class CallClient`:

  ```swift
  class CallClient {
      /// Assign a remote participant to a subscription profile.
      ///
      /// - Example: assign a remote participant to a "presenter" profile.
      ///
      ///   ```
      ///   call.setSubscriptionProfile(for: participantId, "presenter")
      ///   ```
      ///
      /// To define your own subscription profiles, see `updateSubscriptionProfiles()`.
      /// For more advanced subscription settings, see `updateSubscriptions()`.
      func setSubscriptionProfile(
          for participantId: ParticipantId,
          _ profile: SubscriptionProfile,
          completion: ((Result<(), CallClientError>) -> Void)? = nil
      )

      /// Assign remote participants to subscription profiles.
      ///
      /// - Example: assign a remote participant to a "presenter" profile and another remote participant to an "audience" profile.
      ///
      ///   ```
      ///   call.setSubscriptionProfile([
      ///       participantId1: "presenter",
      ///       participantId2: "audience"
      ///   ])
      ///   ```
      ///
      /// To define your own subscription profiles, see `updateSubscriptionProfiles()`.
      /// For more advanced subscription settings, see `updateSubscriptions()`.
      func setSubscriptionProfile(
          _ participantIdToProfile: [ParticipantId: SubscriptionProfile],
          completion: ((Result<(), CallClientError>) -> Void)? = nil
      )

      // ...
  }
  ```

### Removed

- Overloads for `func updateInputs(…)` of `class CallClient`.

  ```swift
  class CallClient {
    func updateInputs(
      _ closure: (inout InputSettingsUpdate) -> (),
      completion: ((Result<InputSettings, CallClientError>) -> Void)? = nil
    )
    func updateInputs(
      _ inputs: InputSettingsUpdate,
      completion: ((Result<InputSettings, CallClientError>) -> Void)? = nil
    )

    // ...
  }
  ```

- Overloads for `func updatePublishing(…)` of `class CallClient`.

  ```swift
  class CallClient {
    func updatePublishing(
      _ closure: (inout PublishingSettingsUpdate) -> (),
      completion: ((Result<PublishingSettings, CallClientError>) -> Void)? = nil
    )
    func updatePublishing(
      _ publishing: PublishingSettingsUpdate,
      completion: ((Result<PublishingSettings, CallClientError>) -> Void)? = nil
    )

    // ...
  }
  ```

- Overloads for `func updateSubscriptions(…)` of `class CallClient`.

  ```swift
  class CallClient {
    func updateSubscriptions(
      forParticipants closure: (inout SubscriptionSettingsUpdatesById) -> (),
      completion: ((Result<SubscriptionSettingsById, CallClientError>) -> Void)? = nil
    )
    func updateSubscriptions(
      forParticipants subscriptionsById: SubscriptionSettingsUpdatesById,
      completion: ((Result<SubscriptionSettingsById, CallClientError>) -> Void)? = nil
    )
    func updateSubscriptions(
      forParticipants subscriptionsById: Update<SubscriptionSettingsUpdatesById>,
      completion: ((Result<SubscriptionSettingsById, CallClientError>) -> Void)? = nil
    )
    func updateSubscriptions(
      forParticipantsWithProfiles closure: (inout SubscriptionSettingsUpdatesByProfile) -> (),
      completion: ((Result<SubscriptionSettingsById, CallClientError>) -> Void)? = nil
    )
    func updateSubscriptions(
      forParticipantsWithProfiles subscriptionsByProfile: SubscriptionSettingsUpdatesByProfile,
      completion: ((Result<SubscriptionSettingsById, CallClientError>) -> Void)? = nil
    )
    func updateSubscriptions(
      forParticipantsWithProfiles subscriptionsByProfile: Update<SubscriptionSettingsUpdatesByProfile>,
      completion: ((Result<SubscriptionSettingsById, CallClientError>) -> Void)? = nil
    )
    func updateSubscriptions(
      forParticipants closureForParticipants: (inout SubscriptionSettingsUpdatesById) -> (),
      participantsWithProfiles closureForParticipantsWithProfiles: (inout SubscriptionSettingsUpdatesByProfile) -> (),
      completion: ((Result<SubscriptionSettingsById, CallClientError>) -> Void)? = nil
    )
    func updateSubscriptions(
      forParticipants subscriptionsById: SubscriptionSettingsUpdatesById,
      participantsWithProfiles subscriptionsByProfile: SubscriptionSettingsUpdatesByProfile,
      completion: ((Result<SubscriptionSettingsById, CallClientError>) -> Void)? = nil
    )

    // ...
  }
  ```

- Overloads for `func updateSubscriptionProfiles(…)` of `class CallClient`.

  ```swift
  class CallClient {
    func updateSubscriptionProfiles(
      _ closure: (inout SubscriptionProfileSettingsUpdatesByProfile) -> (),
      completion: ((Result<SubscriptionProfileSettingsByProfile, CallClientError>) -> Void)? = nil
    )
    func updateSubscriptionProfiles(
      _ subscriptionsByProfile: SubscriptionProfileSettingsUpdatesByProfile,
      completion: ((Result<SubscriptionProfileSettingsByProfile, CallClientError>) -> Void)? = nil
    )

    // ...
  }
  ```

- Overloads for `func updateSubscriptionProfiles(…)` of `struct KeyedSettingsUpdate`.

  ```swift
  class CallClient {
    mutating func callAsFunction(
      _ key: Key,
      _ value: Update<Settings>
    )
    mutating func callAsFunction(
      _ key: Key,
      _ value: Settings
    )
    mutating func callAsFunction(
      _ key: Key,
      _ closure: (inout Settings) -> ()
    )
    where
        Settings: ComplexSettingsUpdate

    // ...
  }
  ```

- Protocol `protocol ComplexSettingsUpdate` and conformances.

  ```swift
  protocol ComplexSettingsUpdate {
    init()
  }

  extension /* ... */: ComplexSettingsUpdate {
    // ...
  }
  ```

- Type `enum CallTopology`:

  ```swift
  enum CallTopology {
      // ...
  }
  ```

- Property `topology` in `struct MeetingSession`:

- Before:

  ```swift
  struct MeetingSession {
      let topology: CallTopology

      // ...
  }
  ```

  - After:

    ```swift
    struct MeetingSession {
        // ...
    }
    ```

## [0.6.0] - 2023-01-19

### Added

- Properties on `class CallClient`:

  ```swift
  class CallClient {
      /// The current input settings.
      @Published
      private(set) var inputs: InputSettings

      /// The current publishing settings.
      @Published
      private(set) var publishing: PublishingSettings

      /// The current subscription settings.
      ///
      /// This contains subscription settings for participants which
      /// are already in the call as well as future participants which have been pre-configured.
      @Published
      private(set) var subscriptions: SubscriptionSettingsById

      /// The current subscription profile settings.
      ///
      /// This contains the profiles that are currently configured
      /// in this call. The `base` profile is always configured.
      @Published
      private(set) var subscriptionProfiles: SubscriptionProfileSettingsByProfile

      /// The available devices (e.g. cameras, microphones, …).
      @Published
      private(set) var availableDevices: Devices

      /// The current participants.
      @Published
      private(set) var participants: Participants

      /// The current active speaker.
      @Published
      private(set) var activeSpeaker: Participant?

      /// Get the current call state.
      @Published
      private(set) var callState: CallState

      /// The local participant's username.
      @Published
      var username: String? = nil

      @Published
      private(set) var url: URL? = nil
  }
  ```

- Type `protocol CallClientDelegate`:

  ```swift
  protocol CallClientDelegate: AnyObject {
    /// The call state changed, normally as a consequence of invocations to
    /// `CallClient.join()` or `CallClient.leave()`.
    func callClient(_ callClient: CallClient, callStateUpdated state: CallState)

    /// The input settings are updated, normally as a consequence of invocations to
    /// `CallClient.join()`, `CallClient.updateInputs()` or `CallClient.updatePublishing()`.
    func callClient(_ callClient: CallClient, inputsUpdated inputs: InputSettings)

    /// The publishing settings are updated, normally as a consequence of invocations to
    /// `CallClient.join()` or `CallClient.updatePublishing()`.
    func callClient(_ callClient: CallClient, publishingUpdated publishing: PublishingSettings)

    /// A participant has joined the call.
    func callClient(_ callClient: CallClient, participantJoined participant: Participant)

    /// A participant was updated, normally as a consequence of
    /// a participant's metadata getting updated, or its tracks changing.
    func callClient(_ callClient: CallClient, participantUpdated participant: Participant)

    /// A participant has left the call.
    func callClient(_ callClient: CallClient, participantLeft participant: Participant)

    /// The active speaker has changed.
    func callClient(_ callClient: CallClient, activeSpeakerChanged activeSpeaker: Participant?)

    /// The subscription settings are updated, as a consequence of invocations to
    /// `CallClient.updateSubscriptions()`.
    func callClient(_ callClient: CallClient, subscriptionsUpdated subscriptions: SubscriptionSettingsById)

    /// The subscription profile settings are updated, as a consequence of invocations to
    /// `CallClient.updateSubscriptionProfiles()`.
    func callClient(_ callClient: CallClient, subscriptionProfilesUpdated subscriptionProfiles: SubscriptionProfileSettingsByProfile)

    /// An audio device is plugged or unplugged.
    func callClient(_ callClient: CallClient, availableDevicesUpdated availableDevices: Devices)

    /// An error occurred.
    func callClient(_ callClient: CallClient, error: CallClientError)
  }
  ```

- Property `delegate` in `class CallClient`:

  ```swift
  class CallClient {
    weak var delegate: CallClientDelegate?

    // ...
  }
  ```

- Property `permissions` on `struct ParticipantInfo`:

  ```swift
  struct ParticipantInfo {
    // ...

    /// The participant's in-call permissions, present only upon joining.
    let permissions: ParticipantPermissions?
  }
  ```

- Type `struct ParticipantPermissions`:

  ```swift
  /// A participant's in-call permissions.
  struct ParticipantPermissions: Equatable {
    /// Whether the participant has presence
    /// (i.e. whether they show up in others' participants()).
    let hasPresence: Bool

    /// Which kinds of media a participant is allowed to send.
    let canSend: Set<CanSendPermission>
  }
  ```

- Type `enum CanSendPermission`:

  ```swift
  /// Possible values of the canSend participant permission,
  /// which dictates which kinds of media a participant is allowed to send.
  enum CanSendPermission {
      case camera
      case microphone
      case screenVideo
      case screenAudio
      case customVideo
      case customAudio
  }
  ```

  When the local participant's `canSend` permission is updated by a meeting owner, they may end up losing permission to send a kind of media they were previously sending. When permission to send that media is restored, they will automatically resume sending it (assuming `inputs()` and `publishing()` are both still enabled for that media.)

- Type `enum ParticipantLeftReason`:

  ```swift
  /// The reason a participant appears to have left the call.
  enum ParticipantLeftReason: String, RawRepresentable, CaseIterable, Equatable, Hashable {
      /// The participant has lost presence (i.e. their `hasPresence` permissions has been revoked).
      case hidden
      /// The participant has left the room.
      case leftCall
  }
  ```

- Method `callClient(_:participantLeft:withReason:)` in `protocol CallClientDelegate`:

  ```swift
  protocol CallClientDelegate {
    /// A participant has left the call.
    func callClient(_ callClient: CallClient, participantLeft participant: Participant, withReason reason: ParticipantLeftReason)

    // ...
  }
  ```

- Type `enum MediaState`:

  ```swift
  /// The track's state, representing the complete set of
  /// mutually exclusive observable states a track can be in.
  enum MediaState: Equatable, Hashable {
      /// The track is blocked, i.e. does not have permission.
      case blocked
      /// The track is off, but not blocked.
      case off(reasons: Set<MediaOffReason>)
      /// The track has been published and is available to be received, but hasn't been subscribed to.
      case receivable
      /// The track is loading. It has been subscribed to.
      case loading
      /// The track is ready to be played. It has been subscribed to and has finished loading.
      case playable
      /// The track is currently unexpectedly (and hopefully only temporarily) unplayable.
      case interrupted
  }
  ```

- Type `enum MediaOffReason`:

  ```swift
  /// The reason for why a given media was turned off.
  enum MediaOffReason {
    /// The user explicitly wants the media to be off.
    ///
    /// This occurs for remote media with either `isEnabled` or `isPublishing` set to `false` or
    /// local media with `isEnabled` set to `false`.
    case user
    /// The media has been automatically stopped due to bandwidth concerns.
    ///
    /// This only applies to remote media.
    case bandwidth
    /// The media is off due to the sender lacking proper `canSend` permission.
    ///
    /// This only applies to remote media.
    case sendPermission
  }
  ```

- Method `updateRemoteParticipants(_:)` in `class CallClient`:

  ```swift
  /// Modify things about remote participants that you can control as a meeting owner.
  ///
  /// Fails if you're not a meeting owner.
  ///
  /// Returns once the update request has been sent. To handle the update taking effect, listen to the
  /// corresponding delegate method (i.e. `callClient(_:participantUpdated:)`).
  ///
  /// ```
  /// try! call.updateRemoteParticipants([
  ///     remoteParticipantId: .init(
  ///         permissions: .init(
  ///             hasPresence: true,
  ///             canSend: [.camera, .microphone]
  ///         )
  ///     )
  /// ])
  /// ```
  func updateRemoteParticipants(_ updatesById: RemoteParticipantUpdatesById) throws
  ```

- Type alias `RemoteParticipantUpdatesById`:

  ```swift
  typealias RemoteParticipantUpdatesById = [ParticipantId : RemoteParticipantUpdate]
  ```

- Type `struct RemoteParticipantUpdate`:

  ```swift
  /// A desired update to things about a remote participant that you can control as a meeting owner.
  struct RemoteParticipantUpdate {
      /// A desired update to a remote participant's permissions.
      var permissions: ParticipantPermissionsUpdate?

      // ...
  }
  ```

- Type `struct ParticipantPermissionsUpdate`:

  ```swift
  /// A desired update to a participant's in-call permissions.
  struct ParticipantPermissionsUpdate {
      /// Whether the participant has presence (i.e. whether they show up in others' participants()).
      var hasPresence: Bool?

      /// Which kinds of media a participant is allowed to send.
      var canSend: Set<CanSendPermission>?

      // ...
  }
  ```

### Changed

- Made `func updateInputs(…)` overloads of `class CallClient` asynchronous.

  - Before:

    ```swift
    class CallClient {
      func updateInputs(_ closure: (inout InputSettingsUpdate) -> ()) throws -> InputSettings
      func updateInputs(_ inputs: InputSettingsUpdate) throws -> InputSettings
      func updateInputs(_ inputs: Update<InputSettingsUpdate>) throws -> InputSettings

      // ...
    }
    ```

  - After:

    ```swift
    class CallClient {
      func updateInputs(
          _ closure: (inout InputSettingsUpdate) -> (),
          completion: ((Result<InputSettings, CallClientError>) -> Void)? = nil
      )
      func updateInputs(
        _ inputs: InputSettingsUpdate,
        completion: ((Result<InputSettings, CallClientError>) -> Void)? = nil
      )
      func updateInputs(
        _ inputs: Update<InputSettingsUpdate>,
        completion: ((Result<InputSettings, CallClientError>) -> Void)? = nil
      )

      // ...
    }
    ```

- Made `CallClient` execute on the `@MainActor`.

- Marked properties `username` and `url` of `class CallClient` as `@Published`:

  ```swift
  class CallClient {
      /// The local participant's username.
      @Published
      var username: String? = nil

      /// The room's url.
      @Published
      private(set) var url: URL? = nil
  }
  ```

### Removed

- Property `var events: CallClientEventPublishers` in `class CallClient`.

- Type `struct CallClientEventPublishers`.

- Type `enum Event`.

- Type `enum EventAction`.

- Type `struct CallStateUpdatedEvent`.

- Type `struct InputsUpdatedEvent`.

- Type `struct PublishingUpdatedEvent`.

- Type `struct ParticipantJoinedEvent`.

- Type `struct ParticipantUpdatedEvent`.

- Type `struct ParticipantLeftEvent`.

- Type `struct ActiveSpeakerChangedEvent`.

- Type `struct SubscriptionsUpdatedEvent`.

- Type `struct SubscriptionProfilesUpdatedEvent`.

- Type `struct AvailableDevicesUpdatedEvent`.

- Type `struct ErrorEvent`.

## [0.5.0] - 2022-11-11

### Added

- Type `struct MeetingToken`:

  ```swift
  /// Meeting token for controlling room access and session configuration on a per-user basis.
  struct MeetingToken {
      /// String-representation of the meeting token,
      /// as returned from the Daily REST API.
      let stringValue: String

      /// Creates a meeting token from its string representation,
      /// as returned from the Daily REST API.
      init(stringValue: String)
  }
  ```

### Changed

- Method signature of method `join(url:settings:)` to `join(url:token:settings:)` in `CallClient`:

  - Before:

    ```swift
    class CallClient {
        /// Joins a room with the given `DailyCallClientSettings`.
        func join(
            url: URL,
            settings: ClientSettingsUpdate = .init()
        ) throws
    }
    ```

  - After:

    ```swift
    class CallClient {
        /// Joins a room with the given `DailyCallClientSettings`.
        func join(
            url: URL,
            token: MeetingToken? = nil,
            settings: ClientSettingsUpdate = .init()
        ) throws
    }
    ```

## [0.4.0] - 2022-09-30

### Added

- Type `protocol ComplexSettingsUpdate`:

  ```swift
  protocol ComplexSettingsUpdate {
      init()
  }

  extension ComplexSettingsUpdate {
      mutating func callAsFunction<Value>(
          _ keyPath: WritableKeyPath<Self, Update<Value>?>,
          _ value: Update<Value>
      )

      mutating func callAsFunction<Value>(
          _ keyPath: WritableKeyPath<Self, Update<Value>?>,
          _ value: Value
      )

      mutating func callAsFunction<Value: ComplexSettingsUpdate>(
          _ keyPath: WritableKeyPath<Self, Update<Value>?>,
          _ closure: (inout Value) -> ()
      )
  }
  ```

- Type `struct KeyedSettings<K, V>` and corresponding type-aliases:

  ```swift
  typealias KeyedSettings<Key: Hashable, Settings> = [Key: Settings]

  typealias SubscriptionSettingsById = KeyedSettings<ParticipantId, SubscriptionSettings>
  typealias SubscriptionProfileSettingsByProfile = KeyedSettings<SubscriptionProfile, SubscriptionProfileSettings>
  ```

- Type `struct KeyedSettingsUpdate<K, V>` and corresponding type-aliases:

  ```swift
  struct KeyedSettingsUpdate<Key: Hashable, Settings>: ExpressibleByDictionaryLiteral, Sequence, Collection, Encodable, ComplexSettingsUpdate {
      mutating func callAsFunction(
          _ key: Key,
          _ value: Update<Settings>
      )

      mutating func callAsFunction(
          _ key: Key,
          _ value: Settings
      )

      mutating func callAsFunction(
          _ key: Key,
          _ closure: (inout Settings) -> ()
      )
      where
          Settings: ComplexSettingsUpdate

      // ...
  }

  typealias SubscriptionSettingsUpdatesById = KeyedSettingsUpdate<ParticipantId, SubscriptionSettingsUpdate>
  typealias SubscriptionSettingsUpdatesByProfile = KeyedSettingsUpdate<SubscriptionProfile, SubscriptionSettingsUpdate>
  typealias SubscriptionProfileSettingsUpdatesByProfile = KeyedSettingsUpdate<SubscriptionProfile, SubscriptionProfileSettingsUpdate>
  ```

- Method overloads for `func updateInputs(…)` in `class CallClient`:

  ```swift
  class CallClient {
    /// Enable and/or configure media devices for the call, like a camera and microphone.
    func updateInputs(_ inputs: InputSettingsUpdate) throws -> InputSettings

    /// Enable and/or configure media devices for the call, like a camera and microphone.
    func updateInputs(_ closure: (inout InputSettingsUpdate) -> ()) throws -> InputSettings

    // ...
  }
  ```

- Method overloads for `func updatePublishing(…)` in `class CallClient`:

  ```swift
  class CallClient {
    /// Publish and/or configure quality or bandwidth for different media tracks, like the video and audio tracks.
    func updatePublishing(_ publishing: PublishingSettingsUpdate) throws -> PublishingSettings

    /// Publish and/or configure quality or bandwidth for different media tracks, like the video and audio tracks.
    func updatePublishing(_ closure: (inout PublishingSettingsUpdate) -> ()) throws -> PublishingSettings

    // ...
  }
  ```

- Method overloads for `func updateSubscriptions(…)` in `class CallClient`:

  ```swift
  class CallClient {
      /// Configure how (or if) to subscribe to remote media tracks.
      func updateSubscriptions(
          forParticipants subscriptionsById: SubscriptionSettingsUpdatesById
      ) throws -> SubscriptionSettingsById

      /// Configure how (or if) to subscribe to remote media tracks.
      func updateSubscriptions(
          forParticipants closure: (inout SubscriptionSettingsUpdatesById) -> ()
      ) throws -> SubscriptionSettingsById

      /// Configure how (or if) to subscribe to remote media tracks.
      func updateSubscriptions(
          forParticipantsWithProfiles subscriptionsByProfile: SubscriptionSettingsUpdatesByProfile
      ) throws -> SubscriptionSettingsById

      /// Configure how (or if) to subscribe to remote media tracks.
      func updateSubscriptions(
          forParticipantsWithProfiles closure: (inout SubscriptionSettingsUpdatesByProfile) -> ()
      ) throws -> SubscriptionSettingsById

      /// Configure how (or if) to subscribe to remote media tracks.
      func updateSubscriptions(
          forParticipants subscriptionsById: SubscriptionSettingsUpdatesById,
          participantsWithProfiles subscriptionsByProfile: SubscriptionSettingsUpdatesByProfile
      ) throws -> SubscriptionSettingsById

      /// Configure how (or if) to subscribe to remote media tracks.
      func updateSubscriptions(
          forParticipants closureForParticipants: (inout SubscriptionSettingsUpdatesById) -> (),
          participantsWithProfiles closureForParticipantsWithProfiles: (inout SubscriptionSettingsUpdatesByProfile) -> ()
      ) throws -> SubscriptionSettingsById

      // ...
  }
  ```

- Method `func updateSubscriptionProfiles(…)` in `class CallClient`:

  ```swift
  class CallClient {
      /// Insert or modify subscription media settings which apply to an entire profile.
      func updateSubscriptionProfiles(
          _ subscriptionsById: SubscriptionProfileSettingsUpdatesByProfile
      ) throws -> SubscriptionProfileSettingsByProfile

      /// Insert or modify subscription media settings which apply to an entire profile.
      func updateSubscriptionProfiles(
          _ closure: (inout SubscriptionProfileSettingsUpdatesByProfile) -> ()
      ) throws -> SubscriptionProfileSettingsByProfile

      // ...
  }
  ```

### Fixed

- Mutability of `subscriptionState`/`receiveSettings` properties on `struct CameraSubscriptionSettingsUpdate`:

  - Before:

    ```swift
    struct CameraSubscriptionSettingsUpdate {
        let subscriptionState: Update<SubscriptionState>?
        let receiveSettings: Update<VideoReceiveSettingsUpdate>?

        // ...
    }
    ```

  - After:

    ```swift
    struct CameraSubscriptionSettingsUpdate {
        var subscriptionState: Update<SubscriptionState>?
        var receiveSettings: Update<VideoReceiveSettingsUpdate>?

        // ...
    }
    ```

## [0.3.1] - 2022-07-27

### Fixed

- Added missing version number in framework bundle.

## [0.3.0] - 2022-07-22

### Added

- Property `var username: String?` in `class CallClient` (default: `nil`):

  ```swift
  class CallClient {
      /// The local participant's username.
      var username: String? = nil
      // ...
  }
  ```

- Property `var videoScaleMode` in `class VideoView` (default: `.fill`):

  ```swift
  class VideoView {
      /// The view's video scale mode.
      var videoScaleMode: VideoView.VideoScaleMode = .fill

      // ...
  }
  ```

- Type `enum VideoScaleMode` in `class VideoView`:

  ```swift
  final class VideoView: UIView {
      enum VideoScaleMode {
          case fit
          case fill
      }

      // ...
  }
  ```

- Methods `func updateSubscriptions(…)` in `class CallClient`:

  ```swift
  class CallClient {
      /// Configure how (or if) to subscribe to remote media tracks.
      func updateSubscriptions(
          forParticipants: Update<SubscriptionSettingsUpdatesById>
      ) throws -> SubscriptionSettingsById

      /// Configure how (or if) to subscribe to remote media tracks.
      func updateSubscriptions(
          forParticipantsWithProfiles: Update<SubscriptionSettingsUpdatesByProfile>
      ) throws -> SubscriptionSettingsById

      /// Configure how (or if) to subscribe to remote media tracks.
      func updateSubscriptions(
          forParticipants: Update<SubscriptionSettingsUpdatesById>,
          participantsWithProfiles: Update<SubscriptionSettingsUpdatesByProfile>
      ) throws -> SubscriptionSettingsById

      // ...
  }
  ```

- Method `func updateSubscriptionProfiles(…)` in `class CallClient`:

  ```swift
  class CallClient {
      /// Insert or modify subscription media settings which apply to an entire profile.
      func updateSubscriptionProfiles(
          _: Update<SubscriptionProfileSettingsUpdatesByProfile>
      ) throws -> SubscriptionProfileSettingsByProfile

      // ...
  }
  ```

- Property `var subscriptions` in `class CallClient`:

  ```swift
  class CallClient {
      /// The current subscription settings.
      var subscriptions: SubscriptionSettings

      // ...
  }
  ```

- Property `var subscriptionProfiles` in `class CallClient`:

  ```swift
  class CallClient {
      /// The current subscription profile settings.
      var subscriptionProfiles: SubscriptionProfileSettings

      // ...
  }
  ```

- Property `var remote` in `struct Participants`:

  ```swift
  struct Participants {
      /// Remote participants.
      var remote: [PeerId: Participant] { get }

      // ...
  }
  ```

- Properties `var screenVideo` / `var screenAudio` in `struct Participants`:

  ```swift
  struct ParticipantMedia {
      /// The participant's screen video track and track state.
      let screenVideo: ParticipantVideoInfo
      /// The participant's screen audio track and track state.
      let screenAudio: ParticipantAudioInfo
      // ...
  }
  ```

- Type `struct ActiveSpeakerChangedEvent`:

  ```swift
  /// Event emitted when the active speaker has changed.
  struct ActiveSpeakerChangedEvent {
      let participant: Participant?
  }
  ```

- Variant `.activeSpeakerChanged(_)` in `enum Event`:

  ```swift
  enum Event {
      /// Event emitted when the active speaker has changed.
      case activeSpeakerChanged(ActiveSpeakerChangedEvent)

      // ...
  }
  ```

- Method `activeSpeaker()` in `class CallClient`:

  ```swift
  class CallClient {
      /// The current active speaker.
      func activeSpeaker() -> Participant?

      // ...
  }
  ```

- Initializer `init(_:)` in `struct ClientSettingsUpdate`:

  ```swift
  struct ClientSettingsUpdate {
      init(_ closure: (inout Self) -> ())

      // ...
  }
  ```

### Changed

- Name of `struct VideoEncodingsSettings` type, renaming it to `struct VideoEncodingSettingsByQuality`.

  - Before:

    ```swift
    struct VideoEncodingsSettings {
        // ...
    }
    ```

  - After:

    ```swift
    struct VideoEncodingSettingsByQuality {
        // ...
    }
    ```

- Property `override var intrinsicContentSize: CGSize` in `class VideoView`:

  `VideoView` now returns an intrinsic content size based on its video size.

- Name of `struct PeerId` type, renaming it to `struct ParticipantId`.

  - Before:

    ```swift
    struct PeerId {
        // ...
    }
    ```

  - After:

    ```swift
    struct ParticipantId {
        // ...
    }
    ```

- Getter functions on `class CallClient`, converting them to read-only properties:

  - Before:

    ```swift
    class CallClient {
        /// The current active speaker.
        func inputs() -> InputSettings

        /// The current publishing settings.
        func publishing() -> PublishingSettings

        /// The available devices (e.g. cameras, microphones, …).
        func availableDevices() throws -> Devices

        /// The current participants.
        func participants() -> Participants

        /// The current active speaker.
        func activeSpeaker() -> Participant?

        /// Get the current call state.
        func callState() -> CallState

        // ...
    }
    ```

  - After:

    ```swift
    class CallClient {
        /// The current active speaker.
        var inputs: InputSettings { get }

        /// The current publishing settings.
        var publishing: PublishingSettings { get }

        /// The available devices (e.g. cameras, microphones, …).
        var availableDevices: Devices { get throws }

        /// The current participants.
        var participants: Participants { get }

        /// The current active speaker.
        var activeSpeaker: Participant? { get }

        /// Get the current call state.
        var callState: CallState { get }

        // ...
    }
    ```

- Properties (and corresponding initializer) on `class CallClient`, wrapping them in `Update<…>`

  - Before:

    ```swift
    struct ClientSettingsUpdate {
        /// Settings used to select and configure media inputs.
        var inputs: InputSettingsUpdate

        /// Settings used to select and configure track publishing.
        var publishing: PublishingSettingsUpdate

        init(
            inputs: InputSettingsUpdate = .init(),
            publishing: PublishingSettingsUpdate = .init()
        )

        // ...
    }
    ```

  - After:

    ```swift
    struct ClientSettingsUpdate {
        /// Settings used to select and configure media inputs.
        var inputs: Update<InputSettingsUpdate>?

        /// Settings used to select and configure track publishing.
        var publishing: Update<PublishingSettingsUpdate>?

        init(
            inputs: Update<InputSettingsUpdate>? = nil,
            publishing: Update<PublishingSettingsUpdate>? = nil
        )

        // ...
    }
    ```

### Removed

- Leaked internal type `struct MediaStreamTrackPointer`:

  ```swift
  struct MediaStreamTrackPointer {
      // ...
  }
  ```

- Unused type `enum AudioSendSettingsMaxQuality`:

  ```swift
  enum AudioSendSettingsMaxQuality {
      // ...
  }
  ```

- Unused type `enum DeviceId`:

  ```swift
  enum DeviceId {
      // ...
  }
  ```

- Unused type `enum Error`:

  ```swift
  enum Error {
      // ...
  }
  ```

### Fixed

- A bug where the settings passed to `callClient.join(url:settings:)` were ignored.

## [0.2.0] - 2022-06-14

### Changed

<!-- for changes in existing functionality -->

- Types of properties on `struct InputSettings`, making them non-optional:

  - Before:

    ```swift
    struct InputSettings {
        var camera: CameraInputSettings?
        var microphone: MicrophoneInputSettings?

        // ...
    }
    ```

  - After:

    ```swift
    struct InputSettings {
        var camera: CameraInputSettings
        var microphone: MicrophoneInputSettings

        // ...
    }
    ```

- Types of properties on `struct CameraInputSettings`, making them non-optional:

  - Before:

    ```swift
    struct CameraInputSettings {
        var isEnabled: Bool?
        var settings: VideoMediaTrackSettings?

        // ...
    }
    ```

  - After:

    ```swift
    struct CameraInputSettings {
        var isEnabled: Bool
        var settings: VideoMediaTrackSettings

        // ...
    }
    ```

- Types of properties on `struct MicrophoneInputSettings`, making them non-optional:

  - Before:

    ```swift
    struct MicrophoneInputSettings {
        var isEnabled: Bool?
        var settings: AudioMediaTrackSettings?

        // ...
    }
    ```

  - After:

    ```swift
    struct MicrophoneInputSettings {
        var isEnabled: Bool
        var settings: AudioMediaTrackSettings

        // ...
    }
    ```

- Types of properties on `struct PublishingSettings`, making them non-optional:

  - Before:

    ```swift
    struct PublishingSettings {
        let camera: CameraPublishingSettings?
        let microphone: MicrophonePublishingSettings?

        // ...
    }
    ```

  - After:

    ```swift
    struct PublishingSettings {
        let camera: CameraPublishingSettings
        let microphone: MicrophonePublishingSettings

        // ...
    }
    ```

- Types of properties on `struct CameraPublishingSettings`, making them non-optional:

  - Before:

    ```swift
    struct CameraPublishingSettings {
        let isPublishing: Bool?
        let sendSettings: VideoSendSettings?
        let enableInputOnPublish: Bool?

        // ...
    }
    ```

  - After:

    ```swift
    struct CameraPublishingSettings {
        let isPublishing: Bool
        let sendSettings: VideoSendSettings
        let enableInputOnPublish: Bool

        // ...
    }
    ```

- Types of properties on `struct MicrophonePublishingSettings`, making them non-optional:

  - Before:

    ```swift
    struct MicrophonePublishingSettings {
        let isPublishing: Bool?
        let sendSettings: AudioSendSettings?
        let enableInputOnPublish: Bool?

        // ...
    }
    ```

  - After:

    ```swift
    struct MicrophonePublishingSettings {
        let isPublishing: Bool
        let sendSettings: AudioSendSettings
        let enableInputOnPublish: Bool

        // ...
    }
    ```

- Types of properties on `struct VideoMediaTrackSettings`, making them non-optional:

  - Before:

    ```swift
    struct VideoMediaTrackSettings {
        var width: MediaTrackWidth?
        var height: MediaTrackHeight?
        var frameRate: MediaTrackFrameRate?
        var facingMode: MediaTrackFacingMode?

        // ...
    }
    ```

  - After:

    ```swift
    struct VideoMediaTrackSettings {
        var width: MediaTrackWidth
        var height: MediaTrackHeight
        var frameRate: MediaTrackFrameRate
        var facingMode: MediaTrackFacingMode

        // ...
    }
    ```

- Types of properties on `struct AudioSendSettingsConfig`, making them non-optional:

  - Before:

    ```swift
    struct AudioSendSettingsConfig {
        var channelConfig: AudioSendSettingsChannelConfig?

        // ...
    }
    ```

  - After:

    ```swift
    struct AudioSendSettingsConfig {
        var channelConfig: AudioSendSettingsChannelConfig

        // ...
    }
    ```

- Types of properties on `struct VideoEncodingSettings`, making them non-optional:

  - Before:

    ```swift
    struct VideoEncodingSettings {
        var maxBitrate: UInt32?
        var maxFramerate: Float64?
        var scaleResolutionDownBy: Float64?

        // ...
    }
    ```

  - After:

    ```swift
    struct VideoEncodingSettings {
        var maxBitrate: UInt32
        var maxFramerate: Float64
        var scaleResolutionDownBy: Float64

        // ...
    }
    ```

- Types of properties on `struct VideoSendSettings`, making them non-optional:

  - Before:

    ```swift
    struct VideoSendSettings {
        let maxQuality: VideoSendSettingsMaxQuality?
        let encodings: VideoEncodingsSettings?

        // ...
    }
    ```

  - After:

    ```swift
    struct VideoSendSettings {
        let maxQuality: VideoSendSettingsMaxQuality
        let encodings: VideoEncodingsSettings

        // ...
    }
    ```

- Properties on `struct VideoEncodingsSettings`, replacing dictionary with individual properties per value:

  - Before:

    ```swift
    struct VideoEncodingsSettings {
        typealias Key = VideoSendSettingsMaxQuality
        typealias Value = VideoEncodingSettings
        let settings: [Key: Value]

        // ...
    }
    ```

  - After:

    ```swift
    struct VideoEncodingsSettings {
        let low: VideoEncodingSettings
        let medium: VideoEncodingSettings?
        let high: VideoEncodingSettings?

        // ...
    }
    ```

## [0.1.1] - 2022-04-14

Initial release.
