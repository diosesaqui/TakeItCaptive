#!/usr/bin/env bash
# Builds the four Home/Storm sky loops and their stills from the Higgsfield
# clips. Needs ffmpeg with libx265.
#
#   scripts/build_storm_loops.sh <dir with the four clips>
#
# The clips keep their Higgsfield names; each stage is matched by the source
# generation's id, which the upscaled file's name may or may not carry, so the
# mapping below lists both the original id and the 2K upscale job id.
#
#   stage 1 gathering : ffc1e267 (upscale 6a9251c4)
#   stage 2 building  : dd6ca3bf (upscale 4f739ef8)
#   stage 3 raging    : 420a81ec (upscale 57604212)
#   stage 4 breaking  : b9538633 (upscale 12d998c5)
#
# Loops 1 to 3: seconds 1 to the end, with the last second crossfaded into
# the first, so the loop has no seam (about 9 s). Loop 4: seconds 7 to 10
# forward, then back (6 s). Output is HEVC (hvc1) at the clip's own size,
# no audio. Stills are one frame per stage, as JPEG: full size for the app,
# 720 wide for the widget.
set -euo pipefail

src="${1:?pass the folder that holds the four clips}"
root="$(cd "$(dirname "$0")/.." && pwd)"
out="$root/TakeItCaptive/Resources/Storm"
assets=("$root/TakeItCaptive/Resources/Assets.xcassets" "$root/TakeItCaptiveWidget/Assets.xcassets")
crf="${CRF:-24}"

find_clip() {
  local f
  for id in "$@"; do
    f=$(find "$src" -maxdepth 1 -type f \( -name "*$id*.mp4" -o -name "*$id*.mov" \) | head -n 1)
    if [ -n "$f" ]; then echo "$f"; return 0; fi
  done
  echo "No clip for $*" >&2
  return 1
}

encode() { # in, filter, out
  ffmpeg -v error -y -i "$1" -filter_complex "$2" -map "[v]" -an \
    -c:v libx265 -preset slow -crf "$crf" -tag:v hvc1 -pix_fmt yuv420p \
    -x265-params log-level=error -movflags +faststart "$3"
}

still() { # in, time, name
  # The app gets the full frame; the widget a 720-wide copy, since widgets
  # have a tight memory limit and never fill a whole screen.
  ffmpeg -v error -y -ss "$2" -i "$1" -frames:v 1 -q:v 3 "${assets[0]}/$3.imageset/$3.jpg"
  ffmpeg -v error -y -ss "$2" -i "$1" -frames:v 1 -vf "scale=720:-2:flags=lanczos" -q:v 3 "${assets[1]}/$3.imageset/$3.jpg"
}

loop_crossfade() { # in, out
  local d
  d=$(ffprobe -v error -show_entries format=duration -of csv=p=0 "$1")
  local body_end
  body_end=$(python3 -c "print(round($d - 1, 3))")
  encode "$1" "[0:v]split[a][b];[a]trim=1:$d,setpts=PTS-STARTPTS[main];[b]trim=0:1,setpts=PTS-STARTPTS[head];[main]split[m1][m2];[m1]trim=0:$(python3 -c "print(round($body_end - 1, 3))"),setpts=PTS-STARTPTS[body];[m2]trim=$(python3 -c "print(round($body_end - 1, 3))"),setpts=PTS-STARTPTS[tail];[tail][head]xfade=transition=fade:duration=1:offset=0[blend];[body][blend]concat=n=2:v=1[v]" "$2"
}

loop_pingpong() { # in, out
  encode "$1" "[0:v]trim=7:10,setpts=PTS-STARTPTS,split[f][r0];[r0]reverse[r];[f][r]concat=n=2:v=1[v]" "$2"
}

g=$(find_clip ffc1e267 6a9251c4); b=$(find_clip dd6ca3bf 4f739ef8)
r=$(find_clip 420a81ec 57604212); k=$(find_clip b9538633 12d998c5)

loop_crossfade "$g" "$out/storm_stage1_gathering.mov"
loop_crossfade "$b" "$out/storm_stage2_building.mov"
loop_crossfade "$r" "$out/storm_stage3_raging.mov"
loop_pingpong  "$k" "$out/storm_stage4_breaking.mov"

still "$out/storm_stage1_gathering.mov" 2 sky_storm_stage1_gathering
still "$out/storm_stage2_building.mov"  2 sky_storm_stage2_building
still "$out/storm_stage3_raging.mov"    2 sky_storm_stage3_raging
still "$out/storm_stage4_breaking.mov"  0 sky_storm_stage4_breaking

for f in "$out"/storm_stage*.mov; do
  printf '%s ' "$(basename "$f")"
  ffprobe -v error -select_streams v:0 -show_entries stream=width,height -show_entries format=duration -of csv=p=0 "$f" | tr '\n' ' '
  echo
done
