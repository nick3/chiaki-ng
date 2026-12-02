#!/bin/zsh
set -euo pipefail

# Preserve the original simulator/debug defaults and optional device install.
case "${CHIAKI_PLATFORM:-ios-simulator}" in
    ios|ios-simulator) ;;
    *) echo 'CHIAKI_PLATFORM must be ios or ios-simulator' >&2; exit 1 ;;
esac
export CONFIGURATION="${CONFIGURATION:-debug}"
export IOS_IPA="${IOS_IPA:-0}"
exec "${0:A:h}/build-apple.sh" "${CHIAKI_PLATFORM:-ios-simulator}"
