# Apple Silicon macOS and iPadOS builds

The pinned `chiaki-ng-swift` submodule builds native SwiftUI clients for
Apple Silicon Macs running macOS 26 or later and iPads running iPadOS 26
or later. They share the stream bridge, VideoToolbox and Metal video path,
audio output, and desktop INI transfer. The iPad client also has a touch
controller.

Initialize the client and its core with:

```sh
git submodule update --init --recursive ios/chiaki-ng-swift
```

## Build the release packages

Run these commands on an Apple Silicon Mac with Xcode, CMake, Ninja, and
pkg-config. The second command uses your Apple Development signing identity
and an iOS development profile covering the bundle ID and target iPad.

```sh
ios/build-apple.sh macos
IOS_BUNDLE_ID=YOUR_REGISTERED_BUNDLE_ID IOS_TEAM=YOUR_TEAM_ID ios/build-apple.sh ios
```

- The Mac app is `ios/chiaki-ng-swift/.build/chiaki-ng.app`. Set
  `CHIAKI_CODE_SIGN_IDENTITY` to select a Mac signing identity. The script
  falls back to ad hoc signing when no identity is configured.
- The iPad package is `ios/chiaki-ng-swift/.build/ios/chiaki-ng.ipa`.
  Building the IPA does not require a connected device. Install the signed
  IPA on a provisioned iPad using Apple Configurator or Xcode.

The build entry point selects each platform's Swift build directory and
applies the parent repository's patches to the pinned source for that build.

## Smooth a 30 fps PS5 game on a 60 Hz display

In the console's picture settings, select the network you use, choose a
720p or 1080p stream at 60 fps with SDR, and set **Presentation frame rate**
to **Smooth 30 fps games to 60 fps**. During a stream, the same option is
available in the picture menu. Spatial upscaling is independent.

The player looks for alternating new and repeated pictures. Once it identifies
that pattern, VideoToolbox generates a midpoint between successive new pictures
and the client presents at 60 Hz. Native 60 fps motion and uncertain patterns
pass through as received. A scene where only a small cursor moves may stay at
its original cadence. The Presentation section of stream diagnostics
shows whether the pattern has been identified and how many repeats were skipped.
For a 30 fps stream, **60 fps (2×)** generates a midpoint between each pair
of source frames directly.

## Simulator and device development

Build a simulator app:

```sh
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer \
  CONFIGURATION=debug \
  CHIAKI_PLATFORM=ios-simulator \
  CHIAKI_LAUNCH_APP=0 \
  ios/build-ipados.sh
```

Build and install a development-signed device app after setting a bundle
identifier and team that already have a provisioning profile:

```sh
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer \
  IOS_BUNDLE_ID=YOUR_REGISTERED_BUNDLE_ID \
  IOS_TEAM=YOUR_TEAM_ID \
  IOS_DEVICE=YOUR_IPAD_UDID \
  CONFIGURATION=debug \
  CHIAKI_PLATFORM=ios \
  CHIAKI_LAUNCH_APP=1 \
  ios/build-ipados.sh
```

`IOS_BUNDLE_ID` must belong to the selected Apple development team and have
an installed iOS App Development provisioning profile. The script does not
make an unavailable identifier usable. The device must be paired, unlocked,
reachable through USB or the same local network, and have Developer Mode
enabled.

The Swift submodule is pinned to commit
`2cd4d153302280a8d8c72c85cfebc4de3195c7c9`. Its nested
`chiaki-ng-core` submodule supplies the C++ protocol, registration, audio,
video, and stream session implementation. The build entry point rebuilds
the matching native core, including the live pairing bridge used by the
INI importer.

## Move a paired PS5

1. On Mac or PC, export settings from the classic chiaki-ng profile that is
   already paired. Keep the `.ini` in a private location accessible in Finder
   or Files.
2. On Mac or iPad, choose **Import / Export Settings** on the welcome screen
   or in the console library, then **Import desktop INI**. No PSN sign-in is
   required for this LAN workflow. After import, choose **Done** to view the consoles of
   the imported account. If the desktop export did not include an address,
   set the console's LAN IP before playing.
3. If the PS5 requests a login PIN when connecting, enter its four digits
   and tap the editor's **Done**. This answers the active console session;
   it is not the eight-digit registration code shown in PS5 settings.

**Export paired consoles** writes the current account's LAN registrations,
not a complete backup of desktop preferences. The INI contains **unencrypted
pairing keys**. A desktop import replaces the `chiaki-ng-iPad` profile
(back it up if it exists), not the desktop default. The transfer does not
carry PSN tokens, saved login PINs, or controller mappings.

## Try the controllers

During a stream, tap the gamepad icon near the bottom to show the on-screen
controller. Tap an empty part of the video to reveal the D-pad and shoulder
buttons. To check input without opening a game, move the focus one item right
in the PS5 Control Center, then move it left. The focus should move on the
PS5, not just highlight a button on the iPad.

Connect a physical DualSense to the **iPad**, not the PS5. With the controller
off and unplugged, hold **PS + Create** until the light bar flashes, then select
the controller in the iPad's Bluetooth settings. With touch controls set to
**Automatic**, the on-screen gamepad can hide when a physical pad connects.
Repeat the focus test without touching the screen; check the sticks and the
touchpad in a game that uses them. A touchpad click and a swipe are separate
inputs.

### DualSense feedback on iPad

In **Controls**, select the connected DualSense. Enable **Adaptive Triggers**
and set **Haptics** to **Automatic**. The trigger strength setting caps the
intensity requested by the PS5. In a compatible game, L2 and R2 can apply
different resistance or vibration effects. The iPad translates simple and
ten-zone resistance, break-point resistance, and trigger vibration. Some
compound effects, including bow recoil, have no equivalent in GameController;
unsupported effects release the affected trigger. Ending a session or disconnecting the controller clears
the effects. To try the feature outside a game, tap **Test Adaptive Triggers**
and squeeze L2 and R2. The test releases both triggers after two seconds.

The iPad client maps the PS5 haptic waveform to Core
Haptics on the selected controller. It prefers separate left and right handles
and falls back to a shared haptic engine or standard rumble if necessary.
In the feedback settings, compare the standard rumble test with the game
haptics test. The latter plays a left pulse, a right pulse and a rising
texture through the same waveform conversion used during streaming. Its
result identifies the Core Haptics route available to that controller.

On an M4 iPad Pro with a Bluetooth DualSense, the game haptics test reported
the shared-handle route and the tester felt its final rise in intensity.
This route combines the two sides while preserving changes in strength.
The tester also felt resistance on both triggers in settings and confirmed
adaptive triggers during PS5 gameplay.

During a stream, open full diagnostics and look under **Controller feedback**.
**Waveform output** identifies the active route. **Non-silent blocks
scheduled** counts Core Haptics submissions and **Nonzero console rumble
commands** counts conventional vibration requests from the console. A game
can send both kinds of feedback.

The controller page shows the battery percentage when iPadOS supplies it.
The light bar and player indicator use the system controller APIs. Touchpad
click, touch positions and available motion sensors feed the PS5 input path.
Audio input and output follow the iPad's audio route. A DualSense connected
over Bluetooth does not supply a separate controller speaker, headset jack,
or microphone/mute-light output to this client.
