#!/usr/bin/env bash
# Capture Quilt's example windows, synthesize the narration locally, and render the MP4.
set -euo pipefail

if [[ $# -ne 3 ]]; then
    cat <<'USAGE'
Usage: tools/quilt-video/build.sh PIPER_PYTHON MODEL.onnx MODEL.onnx.json

Use an English Piper voice at 22,050 Hz, such as en_US-lessac-high.
PIPER_PYTHON must have piper-tts and NumPy. The system python3 needs
Pillow and NumPy. Install FFmpeg with libx264 and Fontconfig.
For the original typography, make Aptos and Noto Sans Mono available.
USAGE
    exit 2
fi

voice_python=$(realpath -s -- "$1")
voice_model=$(realpath -- "$2")
voice_config=$(realpath -- "$3")
root=$(cd -- "$(dirname -- "$0")/../.." && pwd)
cd "$root"

out=build/quilt-video
shot_tool=build/quiltshot/quiltshot
mkdir -p "$out"
if [[ ! -x "$shot_tool" ]]; then
    cmake -S tools/quiltshot -B build/quiltshot
    cmake --build build/quiltshot
fi

script=$(mktemp)
trap 'rm -f -- "$script"' EXIT
for example in minimal sandbox; do
    printf 'wait 350\nshot %s/%s.png\n' "$out" "$example" > "$script"
    QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software QT_SCALE_FACTOR=2 \
        "$shot_tool" "examples/$example.qml" "$script"
done

export PYTHONDONTWRITEBYTECODE=1
"$voice_python" tools/quilt-video/audio.py "$voice_model" "$voice_config" --out "$out"
python3 tools/quilt-video/render.py --out "$out" --previews
python3 tools/quilt-video/render.py --out "$out"
