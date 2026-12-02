# Desktop settings UI tests

Use Xcode with an iOS Simulator 26 or newer, and install XcodeGen. Boot the
simulator and install the iOS build of chiaki-ng before running this harness.
The harness drives the installed app and does not build or reinstall it.

Set `SIM_ID` to the booted simulator's UUID. Generate and run the harness from
the repository root.

```sh
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
harness="$(mktemp -d /tmp/chiaki-settings-ui.XXXXXX)"
cp -R ios/Tests/. "$harness/"
(
  cd "$harness"
  xcodegen generate
  xcodebuild -scheme ChiakiUIHarness \
    -destination "platform=iOS Simulator,id=$SIM_ID" \
    -parallel-testing-enabled NO -collect-test-diagnostics never \
    -derivedDataPath "$harness/DerivedData" test
)
```

Use a fresh simulator app data container for the import test. Save an INI for
one paired console with a local address under **On My iPhone** (or **On My
iPad**) → **chiaki-ng**. Set `TEST_RUNNER_CHIAKI_INI_BASENAME` to the filename
without `.ini` before running the command, for example
`export TEST_RUNNER_CHIAKI_INI_BASENAME=chiaki-test`. The import test skips if the
variable is unset. The Local Files picker test needs no INI.

Keep the temporary project, result bundle, video recordings, and INI private.

The optional export test uses a simulator with a saved pairing. Set
`TEST_RUNNER_CHIAKI_EXPORT_DOCUMENTS` to the installed app's local Documents folder.

```sh
data_dir="$(xcrun simctl get_app_container "$SIM_ID" io.github.chiaki-ng.chiaki-ng data)"
export TEST_RUNNER_CHIAKI_EXPORT_DOCUMENTS="$data_dir/Documents"
```

The test skips when that folder already has a default export. Otherwise, it
saves `chiaki-ng-iPad.ini` to the app's local Documents folder through Files.

The Qt 6 helper `compare-pairings.cpp` compares the original desktop INI with
the saved INI without printing their pairing values.

With a paired PS5 visible in the simulator library, set
`TEST_RUNNER_CHIAKI_PAIRED_PS5=1` to run the physical tap regression. It taps
the center of the library's settings button and 12 pt below it in window
coordinates. Both taps must open the two transfer rows. Dismissing the sheet
must return to the same library. The button must expose at least 44 pt of height. To run only this
case, add
`-only-testing:ChiakiUIHarness/DesktopSettingsTransferUITests/testTapsSettingsFromPairedPS5Library`
to the `xcodebuild` invocation.
