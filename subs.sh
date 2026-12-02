#!/bin/sh
# subs.sh <video-or-audio> [out-dir] - macOS one-step Korean subtitles (.srt + .subs.tsv)
set -e
HERE="$(cd "$(dirname "$0")" && pwd)"
IN="$1"
OUT="$2"
if [ -z "$IN" ]; then
  echo "usage: sh subs.sh <video-or-audio> [out-dir]" >&2
  exit 1
fi
if [ -z "$OUT" ]; then
  OUT="$(cd "$(dirname "$IN")" && pwd)"
fi
mkdir -p "$OUT"
NAME="$(basename "$IN")"
NAME="${NAME%.*}"
WAV="$OUT/$NAME.16k.wav"

FF="${EG2_FFMPEG:-ffmpeg}"
"$FF" -y -v error -i "$IN" -vn -ac 1 -ar 16000 -c:a pcm_s16le "$WAV"
sh "$HERE/run_kit.sh" "$WAV" "$OUT"
python3 "$HERE/subs.py" "$OUT/$NAME.16k.final.txt" "$OUT/$NAME.16k.ctc.tsv" --out "$OUT/$NAME.srt"
