#!/usr/bin/env bash
# Converts test recordings to every preset and checks the results with ffprobe.
set -euo pipefail

here="$(cd "$(dirname "$0")/.." && pwd)"
tool="$here/ivr-audio"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
cd "$work"

pass=0; fail=0
ok()  { pass=$((pass + 1)); printf 'pass  %s\n' "$1"; }
bad() { fail=$((fail + 1)); printf 'FAIL  %s\n' "$1"; }
expect_ok()   { local l="${*/#$tool/ivr-audio}"; if "$@" >/dev/null 2>&1; then ok "$l"; else bad "$l (wanted success)"; fi; }
expect_fail() { local l="${*/#$tool/ivr-audio}"; if "$@" >/dev/null 2>&1; then bad "$l (wanted failure)"; else ok "$l fails"; fi; }

# What people usually upload: a stereo 44.1 kHz MP3, a 48 kHz phone memo, a stereo WAV with a space in its name.
ff() { ffmpeg -nostdin -hide_banner -loglevel error -y "$@"; }
ff -f lavfi -i "sine=frequency=440:duration=3:sample_rate=44100" -f lavfi -i "sine=frequency=660:duration=3:sample_rate=44100" \
   -filter_complex "[0][1]amerge=inputs=2" -ac 2 -c:a libmp3lame -b:a 192k "greeting.mp3"
ff -f lavfi -i "sine=frequency=300:duration=2:sample_rate=48000" -c:a aac "memo.m4a"
ff -f lavfi -i "sine=frequency=500:duration=2:sample_rate=44100" -ac 2 -c:a pcm_s16le "after hours.wav"
# Over two minutes of 8 kHz 16-bit audio: past Exotel's 2 MB.
ff -f lavfi -i "sine=frequency=400:duration=130:sample_rate=8000" -ac 1 -c:a pcm_s16le "long.wav"

for p in exotel myoperator asterisk asterisk16 asterisk-alaw asterisk-ulaw asterisk-sln asterisk-sln16 g711-alaw g711-ulaw; do
  expect_ok "$tool" "$p" greeting.mp3 memo.m4a "after hours.wav" -o "out-$p"
done

# Names: spaces become hyphens, extensions are the preset's.
for f in out-exotel/greeting.wav out-exotel/after-hours.wav out-myoperator/memo.mp3 out-asterisk16/greeting.wav16 out-asterisk-alaw/greeting.alaw out-asterisk-ulaw/memo.ulaw; do
  if [ -f "$f" ]; then ok "wrote $f"; else bad "missing $f"; fi
done

# The files themselves, read back with ffprobe.
probe() { ffprobe -v error -select_streams a:0 -show_entries "stream=$2" -of default=nw=1:nk=1 "$1"; }
same() { if [ "$1" = "$2" ]; then ok "$3 = $2"; else bad "$3 = $1, wanted $2"; fi; }
same "$(probe out-exotel/greeting.wav codec_name)" pcm_s16le "exotel codec"
same "$(probe out-exotel/greeting.wav sample_rate)" 8000 "exotel rate"
same "$(probe out-exotel/greeting.wav channels)" 1 "exotel channels"
same "$(probe out-myoperator/greeting.mp3 codec_name)" mp3 "myoperator codec"
same "$(probe out-myoperator/greeting.mp3 sample_rate)" 44100 "myoperator rate"
same "$(probe out-myoperator/greeting.mp3 channels)" 1 "myoperator channels"
same "$(probe out-asterisk16/greeting.wav16 sample_rate)" 16000 "asterisk16 rate"
same "$(probe out-g711-alaw/greeting.wav codec_name)" pcm_alaw "g711-alaw codec"
same "$(probe out-g711-ulaw/greeting.wav codec_name)" pcm_mulaw "g711-ulaw codec"
# A plain 44-byte WAV header: no LIST chunk before the data.
hdr="$(head -c 44 out-asterisk/greeting.wav | LC_ALL=C tr -c '[:print:]' '.')"
case "$hdr" in RIFF????WAVEfmt*data*) ok "asterisk header is plain RIFF/fmt/data";; *) bad "asterisk header: $hdr";; esac
# Raw G.711: one byte a sample, so 3 s at 8 kHz is 24,000 bytes.
same "$(wc -c < out-asterisk-alaw/greeting.alaw | tr -d ' ')" 24000 "alaw raw bytes"
# Raw signed linear: two bytes a sample, so 3 s is 48,000 bytes at 8 kHz and 96,000 at 16 kHz.
same "$(wc -c < out-asterisk-sln/greeting.sln | tr -d ' ')" 48000 "sln raw bytes"
same "$(wc -c < out-asterisk-sln16/greeting.sln16 | tr -d ' ')" 96000 "sln16 raw bytes"
expect_ok   "$tool" check asterisk-sln out-asterisk-sln/greeting.sln

# check: the originals do not fit, the converted files do, size limits are enforced.
expect_fail "$tool" check exotel greeting.mp3
expect_fail "$tool" check asterisk "after hours.wav"
expect_fail "$tool" check myoperator out-exotel/greeting.wav
expect_ok   "$tool" check exotel out-exotel/greeting.wav out-exotel/memo.wav
expect_ok   "$tool" check myoperator out-myoperator/greeting.mp3
expect_ok   "$tool" check asterisk-ulaw out-asterisk-ulaw/greeting.ulaw
expect_fail "$tool" check exotel long.wav
expect_ok   "$tool" check asterisk long.wav

# --normalize still makes a file that fits.
expect_ok "$tool" exotel greeting.mp3 --normalize -o out-norm
# Usage errors.
expect_fail "$tool" nosuchpreset greeting.mp3
expect_fail "$tool" exotel
expect_fail "$tool" exotel missing.mp3 -o out-missing

printf '\n%d passed, %d failed\n' "$pass" "$fail"
[ "$fail" -eq 0 ]
