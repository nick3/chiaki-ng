# Capture the UTC cutoff BEFORE connecting: since=$(date -u '+%FT%TZ')
# LC_ALL=C awk -v since="$since" -f ios/Tests/summarize-stream.awk < chiaki.log
# Use one physical iPad's app log only, oldest rotation first, without overlapping copies.
# Identical Simulator log lines cannot be distinguished. Test one console session at a time.
# Enable Debug for normal health windows. PCM queued and GPU completion cannot prove audible
# sound, host input, a correct PIN, or uninterrupted playback. A no-video session can signal first present.

function utc_key(stamp, fraction) {
    if (stamp !~ /^[0-9]{4}-(0[1-9]|1[012])-(0[1-9]|[12][0-9]|3[01])T([01][0-9]|2[0-3]):[0-5][0-9]:[0-5][0-9](\.[0-9]{1,9})?Z$/) return ""
    fraction = length(stamp) == 20 ? "" : substr(stamp, 21, length(stamp)-21)
    return substr(stamp, 1, 19) "." substr(fraction "000000000", 1, 9)
}

BEGIN {
    cutoff = utc_key(since)
    if (cutoff == "" || ARGC != 1) {
        print "Expected stdin and -v since=YYYY-MM-DDTHH:MM:SSZ" > "/dev/stderr"
        exit 2
    }
}

{
    time_key = utc_key($1)
    if (time_key == "" || time_key < cutoff) next
    message = $0
    if (!sub(/^[^ ]+ \[[A-Z]+\] \[[^]]+\] /, "", message)) next
    if ($3 ~ /^\[ChiakiFeatures\/PlaybackAttemptLog\.swift:[0-9]+$/) {
        if (message ~ /^Playback: (Local|Remote) console, new core for /) {
            active = (message ~ /^Playback: Local console, new core for PS5 /)
            if (active) {
                attempts++
                started = $1
                presented = first_av = last_av = ""
                windows = video = pcm = av = reconnects = 0
            }
        } else if (message ~ /^Playback: Local start to .* failed after [0-9]+ ms/) active = 0
        next
    }
    if (!active) next
    if (($3 ~ /^\[ChiakiNG\/CloudStreamLauncher\.swift:[0-9]+$/ && message ~ /^Cloud: (PS Cloud|PSNow), new core: launching /) ||
        ($3 ~ /^\[ChiakiNG\/GuestStreamLauncher\.swift:[0-9]+$/ && message == "Playback: Joining a shared game")) {
        active = 0
        next
    }
    if ($3 ~ /^\[ChiakiNG\/ConsoleStreamLauncher\.swift:[0-9]+$/) {
        if (!presented && message ~ /^Playback: First video frame presented [0-9]+ ms into start attempt [0-9]+$/) presented = $1
        if (message ~ /^Playback: The connection dropped; the core is reconnecting, attempt [0-9]+$/) reconnects++
        next
    }
    if (!presented || $3 !~ /^\[ChiakiNG\/PlayerOneInput\.swift:[0-9]+$/ || message !~ /^Controller: Stream health: longest main-thread gap /) next
    if (!sub(/; delivery slow video .*/, "", message)) next
    if (!match(message, /, pushed frames \+[0-9]+, buffered /)) next
    has_pcm = (substr(message, RSTART, RLENGTH) ~ /\+[1-9]/)
    if (!match(message, /; video assembled \+[0-9]+, submitted \+[0-9]+, completed \+[0-9]+, replaced /)) next
    has_video = (substr(message, RSTART, RLENGTH) !~ /\+0,/)
    windows++
    video += has_video
    pcm += has_pcm
    if (has_video && has_pcm) {
        av++
        if (!first_av) first_av = $1
        last_av = $1
    }
}

END {
    if (cutoff == "" || ARGC != 1) exit 2
    printf "local_ps5_attempts=%d latest_start_utc=%s first_present=%d first_present_utc=%s ", attempts, started ? started : "-", (presented != ""), presented ? presented : "-"
    printf "health_windows=%d video_windows=%d pcm_windows=%d av_windows=%d first_av_utc=%s last_av_utc=%s reconnects=%d\n", windows, video, pcm, av, first_av ? first_av : "-", last_av ? last_av : "-", reconnects
}
