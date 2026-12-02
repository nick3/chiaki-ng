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
