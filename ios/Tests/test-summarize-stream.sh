#!/bin/sh
set -eu

script=$(dirname "$0")/summarize-stream.awk
route=ChiakiFeatures/PlaybackAttemptLog.swift
player=ChiakiNG/ConsoleStreamLauncher.swift
monitor=ChiakiNG/PlayerOneInput.swift
local_ps5='Playback: Local console, new core for PS5 "private fixture" MAC 00:00:00:00:00:00'
presented='Playback: First video frame presented 123 ms into start attempt 1'
row() {
    printf '2026-12-02T09:%sZ [%s] [%s:42 sample()] %s\n' "$1" "$2" "$3" "$4"
}
health() {
    row "$1" DEBUG "${6:-$monitor}" "Controller: Stream health: longest main-thread gap 20 ms; audio underruns +0 (0 total), overflows +0, dropped frames +0, trims +0 (0 frames), pushed frames +$2, buffered 0 of at most 2048 frames; received audio 2 channels at 48000 Hz; playback input 2 channels at 48000 Hz; video assembled +$3, submitted +$4, completed +$5, replaced +0, rejected +0; delivery slow video +0; private controller fixture"
}
summary() {
    LC_ALL=C awk -v since=2026-12-02T09:00:00.250Z -f "$script"
}
empty='local_ps5_attempts=0 latest_start_utc=- first_present=0 first_present_utc=- health_windows=0 video_windows=0 pcm_windows=0 av_windows=0 first_av_utc=- last_av_utc=- reconnects=0'

ignored=$({
    row 00:00.249 INFO "$route" "$local_ps5"
    row 00:01.000 INFO "$player" "$presented"
    row 00:02.000 INFO Sample/Fixture.swift "$local_ps5"
    row 00:03.000 INFO "$route" 'Playback: Remote console, new core for PS5 other'
    row 00:04.000 INFO "$player" "$presented"
    health 00:09.000 10 10 10 10
} | summary)
test "$ignored" = "$empty" || { echo 'FAIL: historical, fixture or remote input' >&2; exit 1; }

latest=$({
    row 00:00.250 INFO "$route" "$local_ps5"
    row 00:01.000 INFO "$player" "$presented"
    health 00:06.000 10 10 10 10
    row 00:10.000 INFO "$route" "$local_ps5"
    health 00:11.000 10 10 10 10
    row 00:12.000 INFO "$player" "$presented"
    row 00:12.500 INFO "$player" "$presented"
    health 00:13.000 10 10 10 10 Sample/Fixture.swift
    health 00:17.000 0 10 10 10
    health 00:22.000 10 10 10 0
    health 00:27.000 10 10 10 10
    health 00:32.000 10 10 10 10
    row 00:34.000 WARNING "$player" 'Playback: The connection dropped; the core is reconnecting, attempt 1'
    row 00:35.000 INFO ChiakiNG/CloudStreamLauncher.swift 'Cloud: PS Cloud, new core: launching "private title"'
    health 00:37.000 10 10 10 10
    row 00:40.000 INFO "$route" 'Playback: Local console, new core for PS4 other'
    row 00:41.000 INFO "$player" "$presented"
    health 00:46.000 10 10 10 10
} | summary)
expected='local_ps5_attempts=2 latest_start_utc=2026-12-02T09:00:10.000Z first_present=1 first_present_utc=2026-12-02T09:00:12.000Z health_windows=4 video_windows=3 pcm_windows=3 av_windows=2 first_av_utc=2026-12-02T09:00:27.000Z last_av_utc=2026-12-02T09:00:32.000Z reconnects=1'
test "$latest" = "$expected" || { echo 'FAIL: latest local PS5 counters or output allowlist' >&2; exit 1; }

stopped() {
    row 00:10.000 INFO "$route" "$local_ps5"
    row 00:11.000 "$1" "$2" "$3"
    row 00:12.000 INFO "$player" "$presented"
    health 00:17.000 10 10 10 10
}
expected='local_ps5_attempts=1 latest_start_utc=2026-12-02T09:00:10.000Z first_present=0 first_present_utc=- health_windows=0 video_windows=0 pcm_windows=0 av_windows=0 first_av_utc=- last_av_utc=- reconnects=0'
test "$(stopped ERROR "$route" 'Playback: Local start to private fixture failed after 456 ms' | summary)" = "$expected"
test "$(stopped INFO ChiakiNG/GuestStreamLauncher.swift 'Playback: Joining a shared game' | summary)" = "$expected"

if awk -v since=private-fixture -f "$script" </dev/null >/dev/null 2>&1; then
    echo 'FAIL: invalid UTC cutoff accepted' >&2
    exit 1
fi
echo 'PASS: synthetic stream summaries'
