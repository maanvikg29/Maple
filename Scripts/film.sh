#!/bin/zsh
# Films one DEBUG launch of Maple in the simulator, to check that Pip moves smoothly: a screenshot can't show that.
#
#   Scripts/film.sh <name> <out-dir> <seconds> [--box x0,y0,x1,y1] [-- <launch arguments…>]
#
# 1. Installs and launches the last build through Scripts/shoot.sh (build first with Scripts/build.sh), which also
#    saves <out-dir>/<name>.png as the launch starts.
# 2. Records <seconds> of the "$SIMULATOR" simulator (default "iPhone 17") to <out-dir>/<name>.mp4.
# 3. Takes a frame every 0.05 s, at half the screen's width, into <out-dir>/<name>-frames/ (Scripts/video_frames.swift).
# 4. Prints how much the frames change inside the box (Scripts/frame_changes.py: still stretches, then the biggest
#    changes) and writes <out-dir>/<name>-sheet.jpg, of the box only when there is one. The box is in the frames'
#    pixels, half the screenshot's.
# A relative <out-dir> is taken from the repo's root.
#
# Exit 0: filmed and measured. Exit 1: a step failed (the message says which). Exit 64: wrong usage.
set -euo pipefail
cd "${0:A:h}/.."

usage() {
  print -u2 "Usage: Scripts/film.sh <name> <out-dir> <seconds> [--box x0,y0,x1,y1] [-- <launch arguments…>]"
}

(( $# >= 3 )) || { usage; exit 64; }
NAME=$1
OUT=$2
LENGTH=$3
shift 3
[[ -n $NAME && $NAME != */* && $NAME != -* ]] || { print -u2 "film.sh: the name must be a plain file name, not '$NAME'"; exit 64; }
[[ $LENGTH =~ '^[0-9]+([.][0-9]+)?$' ]] || { print -u2 "film.sh: <seconds> must be a number, not '$LENGTH'"; exit 64; }
BOX=()
if [[ ${1:-} == --box ]]; then
  [[ $# -ge 2 && $2 =~ '^[0-9]+,[0-9]+,[0-9]+,[0-9]+$' ]] || { print -u2 "film.sh: --box needs x0,y0,x1,y1"; exit 64; }
  BOX=(--box "$2")
  shift 2
fi
if [[ ${1:-} == -- ]]; then
  shift
elif (( $# > 0 )); then
  print -u2 "film.sh: unknown option '$1' (launch arguments go after --)"
  usage
  exit 64
fi

SIMULATOR="${SIMULATOR:-iPhone 17}"
UDID=$(xcrun simctl list devices available \
  | sed -nE 's/^[[:space:]]+'"$SIMULATOR"' \(([0-9A-F-]{36})\) \(.*\)[[:space:]]*$/\1/p' | head -1)
[[ -n $UDID ]] || { print -u2 "film.sh: no available simulator named \"$SIMULATOR\""; exit 1; }
mkdir -p "$OUT" || { print -u2 "film.sh: can't create $OUT"; exit 1; }

SIMULATOR="$SIMULATOR" zsh Scripts/shoot.sh "$NAME" "$OUT" --no-build --wait 0 -- "$@" > /dev/null \
  || { print -u2 "film.sh: the launch failed (Scripts/shoot.sh)"; exit 1; }
xcrun simctl io "$UDID" recordVideo --codec=h264 --force "$OUT/$NAME.mp4" > "$OUT/$NAME.record.log" 2>&1 &
RECORDER=$!
# Stopped part way (Ctrl-C, or killed), it doesn't leave its recorder running.
trap 'kill -INT $RECORDER 2> /dev/null; exit 1' INT TERM
sleep "$LENGTH"
# Ctrl-C ends the recording and writes the file; a recorder that already stopped has left its reason in the log.
kill -INT $RECORDER 2> /dev/null || true
wait $RECORDER || true
trap - INT TERM
[[ -s $OUT/$NAME.mp4 ]] || { print -u2 "film.sh: no video; see $OUT/$NAME.record.log"; exit 1; }
rm -rf "$OUT/$NAME-frames"
xcrun swift Scripts/video_frames.swift "$OUT/$NAME.mp4" "$OUT/$NAME-frames" 0.05 603 > /dev/null \
  || { print -u2 "film.sh: couldn't take frames from $OUT/$NAME.mp4"; exit 1; }
python3 -I Scripts/frame_changes.py "$OUT/$NAME-frames" "$NAME" "${BOX[@]}"
