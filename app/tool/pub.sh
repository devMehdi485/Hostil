#!/usr/bin/env bash
# Fabrique la vidéo de pub : 1080 × 1920, 60 images par seconde, 30 secondes.
#   tool/pub.sh [dossier de sortie]      (flutter, ffmpeg, python avec numpy ; PYTHON pour en choisir un autre)
# Deux fichiers : fin « Bientôt sur Google Play », et fin « Sur Google Play » pour le jour de la sortie.
set -euo pipefail
cd "$(dirname "$0")/.."
OUT=${1:-build/pub}; PY=${PYTHON:-python3}; W=build/pub
mkdir -p "$OUT" "$W"
render() { PLAN=$1 FIN=${2:-} flutter test --no-pub tool/render/pub.dart > "$W/$1${2:-}.log" 2>&1 || { tail -30 "$W/$1${2:-}.log"; exit 1; }; }
export -f render; export W
PLANS="accroche titre code punchline dessin qui manches podium fin"
printf '%s\n' $PLANS "fin disponible" | xargs -P "${JOBS:-3}" -I{} bash -c 'render {}'
"$PY" tool/pub_audio.py "$W/reperes.json" "$W/son.wav"
gain=$(ffmpeg -hide_banner -i "$W/son.wav" -af loudnorm=I=-14:TP=-1.5:print_format=json -f null - 2>&1 | "$PY" -c "import sys,re,json; m=json.loads(re.search(r'\{[^{}]*\}', sys.stdin.read())[0]); print(round(min(-14-float(m['input_i']), -1.5-float(m['input_tp'])), 2))")
for end in fin fin-disponible; do
  for p in ${PLANS% fin} "$end"; do echo "file '$p.mkv'"; done > "$W/$end.txt"
  name=hostil-pub-bientot; [ "$end" = fin ] || name=hostil-pub-disponible
  ffmpeg -y -loglevel error -f concat -i "$W/$end.txt" -i "$W/son.wav" -vf "scale=out_color_matrix=bt709:out_range=tv,format=yuv420p" -af "volume=${gain}dB" \
    -c:v libx264 -preset medium -crf 17 -profile:v high -colorspace bt709 -color_primaries bt709 -color_trc bt709 -color_range tv -c:a aac -b:a 256k -ar 48000 -shortest -movflags +faststart "$OUT/$name.mp4"
done
ls -lh "$OUT"/hostil-pub-*.mp4
