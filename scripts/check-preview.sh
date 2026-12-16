#!/bin/bash
# Check the moving part of the round, excluding the opening card and the wait for an answer.
# Both exports put the full phone screen in the middle at the same relative height.
set -euo pipefail
movie="${1:?usage: bash scripts/check-preview.sh video.mp4 first-clip-second quiz-second}"
start="${2:?missing first clip time in seconds}"
end="${3:?missing quiz time in seconds}"
duration=$(ffprobe -v error -select_streams v:0 -show_entries stream=duration -of csv=p=0 "$movie")
awk -v a="$start" -v b="$end" -v d="$duration" 'BEGIN {exit !(a >= 0 && b > a && b <= d)}' ||
  { echo "Expected a playback interval within the $duration second movie." >&2; exit 1; }

# The status bar, progress line and word counter can keep moving over a frozen speaker.
ffmpeg -nostdin -v error -xerror -ss "$start" -to "$end" -i "$movie" -an \
  -vf 'crop=ih*0.414:ih*0.59:(iw-ow)/2:ih*0.18,scale=180:256:flags=area,format=gray,freezedetect=n=-60dB:d=0.25,metadata=mode=print:key=lavfi.freezedetect.freeze_start:file=-' \
  -f null - | awk -F= -v start="$start" '
    /lavfi.freezedetect.freeze_start=/ {
      printf "Hold at %.3fs\n", start + $2
      holds++
    }
    END {
      printf "%d holds of 250 ms or longer\n", holds
      exit (holds > 0)
    }'
