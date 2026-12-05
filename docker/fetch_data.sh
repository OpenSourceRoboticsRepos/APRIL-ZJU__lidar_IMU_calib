#!/usr/bin/env bash
# Download Garage-01.bag (63 MB) from the authors' Google Drive folder
# https://drive.google.com/drive/folders/1kYLVLMlwchBsjAoNqnrwq2N2Ow5na4VD
set -e
OUT=${1:-/data/Garage-01.bag}
ID=${2:-1bsXfG8DjobrbMSlAbXqnh0OL25sQo9Z3}
mkdir -p "$(dirname "$OUT")"
curl -fL --retry 3 -o "$OUT" "https://drive.usercontent.google.com/download?id=${ID}&export=download&confirm=t"
head -c 13 "$OUT" | grep -q "#ROSBAG V2.0" || { echo "downloaded file is not a rosbag"; exit 1; }
ls -l "$OUT"
