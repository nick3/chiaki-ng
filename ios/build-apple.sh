#!/bin/zsh
set -euo pipefail

script_dir="${0:A:h}"
swift_dir="$script_dir/chiaki-ng-swift"
if (( $# != 1 )); then
    echo 'Usage: ios/build-apple.sh macos|ios|ios-simulator' >&2
    exit 2
fi
export CHIAKI_PLATFORM="$1"
export CONFIGURATION="${CONFIGURATION:-release}"
export CHIAKI_LAUNCH_APP="${CHIAKI_LAUNCH_APP:-0}"
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
case "$CONFIGURATION" in
    debug|release) ;;
    *) echo 'CONFIGURATION must be debug or release' >&2; exit 2 ;;
esac
case "$CHIAKI_PLATFORM" in
    macos)
        if [[ "$(uname -m)" != arm64 ]]; then
            echo 'The native Mac build requires an arm64 process on Apple silicon.' >&2
            exit 2
        fi
        ;;
    ios)
        export IOS_IPA="${IOS_IPA:-1}"
        if [[ "$IOS_IPA" == 1 && "${CHIAKI_APP_STORE:-0}" == 1 ]]; then
            echo 'The device IPA requires development signing. Unset CHIAKI_APP_STORE.' >&2
            exit 2
        fi
        ;;
    ios-simulator) ;;
    *) echo 'Choose macos, ios, or ios-simulator.' >&2; exit 2 ;;
esac

if [[ "$(git -C "$swift_dir" rev-parse --show-toplevel 2>/dev/null || true)" != "$swift_dir" ]]; then
    echo 'Initialize the Swift client with git submodule update --init --recursive ios/chiaki-ng-swift' >&2
    exit 1
fi

cd "$swift_dir"
mkdir -p .build
# Both platforms build from the same working tree. Keep the lock through packaging and rollback.
exec 9>>.build/apple-build.lock
/usr/bin/lockf 9
active_patch="$swift_dir/.build/apple-build.active.patch"

restore_sources() {
    [[ -f "$active_patch" ]] || return 0
    if git apply -R --check "$active_patch" 2>/dev/null; then
        git apply -R "$active_patch" || return 1
    elif ! git apply --check "$active_patch" 2>/dev/null; then
        echo "The build sources have changed. Resolve the saved overlay at $active_patch before retrying." >&2
        return 1
    fi
    rm -f "$active_patch"
}

# Recover the exact overlay of an interrupted build, even when the parent's patches have changed.
restore_sources
if [[ -n "$(git status --short --ignore-submodules=none)" ]]; then
    echo 'The Swift submodule has local changes. Build from a clean submodule.' >&2
    exit 1
fi
git submodule update --init --recursive

transaction="$(mktemp -d "$swift_dir/.build/apple-build.XXXXXX")"
cleanup() {
    local result=$?
    trap - EXIT
    restore_sources || result=1
    rm -rf "$transaction"
    exit "$result"
}
trap cleanup EXIT
trap 'exit 129' HUP
trap 'exit 130' INT
trap 'exit 143' TERM

# Prepare all overlapping patches against a disposable index before touching any source file.
(
    export GIT_INDEX_FILE="$transaction/index"
    git read-tree HEAD
    for name in package overlay macos build frame-interpolation dualsense; do
        git apply --cached --recount "$script_dir/chiaki-ng-swift-$name.patch"
    done
    git diff --cached --binary --full-index --no-ext-diff --no-textconv --no-renames HEAD > "$transaction/combined.patch"
)
mv "$transaction/combined.patch" "$active_patch"
git apply "$active_patch"

if [[ "$CHIAKI_PLATFORM" == macos ]]; then
    ./Scripts/run-app.sh
else
    ./Scripts/run-ios.sh
fi
