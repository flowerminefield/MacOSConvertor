#!/usr/bin/env bash
# convert.sh — Batch convert videos to H.264 MP4
# Uses osascript for GUI dialogs and a bundled static FFmpeg binary.
# No package manager or external dependencies required.

set -euo pipefail

# ── Locate script dir so we can find bundled ffmpeg ──────────────────────────
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
FFMPEG="$SCRIPT_DIR/ffmpeg"
FFPROBE="$SCRIPT_DIR/ffprobe"

# ── Helper: show an error dialog and exit ────────────────────────────────────
die() {
    osascript -e "display dialog \"$1\" with title \"H.264 Converter\" buttons {\"OK\"} default button \"OK\" with icon stop" 2>/dev/null
    exit 1
}

# ── Helper: show an info dialog ──────────────────────────────────────────────
info() {
    osascript -e "display dialog \"$1\" with title \"H.264 Converter\" buttons {\"OK\"} default button \"OK\" with icon note" 2>/dev/null
}

# ── Helper: yes/no confirm ───────────────────────────────────────────────────
confirm() {
    local result
    result=$(osascript -e "display dialog \"$1\" with title \"H.264 Converter\" buttons {\"Cancel\", \"Convert\"} default button \"Convert\" with icon caution" 2>/dev/null) || return 1
    [[ "$result" == *"Convert"* ]]
}

# ── Check bundled ffmpeg exists and is executable ────────────────────────────
if [[ ! -f "$FFMPEG" ]]; then
    die "Bundled ffmpeg not found.\n\nExpected it at:\n$FFMPEG\n\nMake sure you're running this from inside the h264_converter folder."
fi

chmod +x "$FFMPEG"
[[ -f "$FFPROBE" ]] && chmod +x "$FFPROBE"

# ── macOS Gatekeeper: remove quarantine flag on first run ────────────────────
if xattr "$FFMPEG" 2>/dev/null | grep -q "com.apple.quarantine"; then
    osascript -e "display dialog \"The bundled ffmpeg binary needs permission to run.\n\nClick OK, then enter your password if prompted.\" with title \"H.264 Converter\" buttons {\"OK\"} default button \"OK\" with icon caution" 2>/dev/null
    xattr -d com.apple.quarantine "$FFMPEG" 2>/dev/null || true
    [[ -f "$FFPROBE" ]] && xattr -d com.apple.quarantine "$FFPROBE" 2>/dev/null || true
fi

# ── Pick input folder ────────────────────────────────────────────────────────
INPUT_DIR=$(osascript -e \
    'tell application "Finder"
        set theFolder to choose folder with prompt "Select the folder containing videos to convert:"
        return POSIX path of theFolder
    end tell' 2>/dev/null) || exit 0

INPUT_DIR="${INPUT_DIR%/}"  # strip trailing slash

# ── Pick output folder ───────────────────────────────────────────────────────
OUTPUT_DIR=$(osascript -e \
    'tell application "Finder"
        set theFolder to choose folder with prompt "Select the output folder (where converted files will be saved):"
        return POSIX path of theFolder
    end tell' 2>/dev/null) || exit 0

OUTPUT_DIR="${OUTPUT_DIR%/}"

# ── Quality selection ────────────────────────────────────────────────────────
QUALITY_LABEL=$(osascript -e \
    'choose from list {"High quality — CRF 18 (larger file)", "Balanced — CRF 23 (default)", "Smaller file — CRF 28 (lower quality)"} with title "H.264 Converter" with prompt "Choose encoding quality:" default items {"Balanced — CRF 23 (default)"}' \
    2>/dev/null) || exit 0

case "$QUALITY_LABEL" in
    *"18"*) CRF=18 ;;
    *"28"*) CRF=28 ;;
    *)      CRF=23 ;;
esac

# ── Collect video files ──────────────────────────────────────────────────────
VIDEO_EXTENSIONS=("mp4" "mkv" "avi" "mov" "wmv" "flv" "webm" "ts" "m4v" "mpg" "mpeg" "3gp")

mapfile -t FILES < <(
    find "$INPUT_DIR" -maxdepth 1 -type f | while read -r f; do
        ext="${f##*.}"
        ext_lower="${ext,,}"
        for e in "${VIDEO_EXTENSIONS[@]}"; do
            if [[ "$ext_lower" == "$e" ]]; then
                echo "$f"
                break
            fi
        done
    done | sort
)

TOTAL="${#FILES[@]}"

if [[ "$TOTAL" -eq 0 ]]; then
    die "No supported video files found in:\n$INPUT_DIR\n\nSupported formats: mp4, mkv, avi, mov, wmv, flv, webm, ts, m4v, mpg, mpeg, 3gp"
fi

# ── Confirm before starting ──────────────────────────────────────────────────
confirm "Found $TOTAL video file(s) in:\n$INPUT_DIR\n\nOutput folder:\n$OUTPUT_DIR\n\nQuality: CRF $CRF\n\nStart converting?" || exit 0

# ── Convert ──────────────────────────────────────────────────────────────────
# osascript can't do a live progress bar, so we show a "please wait" notice
# and report progress via terminal + a final summary dialog.

osascript -e "display notification \"Converting $TOTAL file(s)… check Terminal for progress.\" with title \"H.264 Converter\"" 2>/dev/null || true

ERRORS=()
SKIPPED=()
CONVERTED=0

for i in "${!FILES[@]}"; do
    FILE="${FILES[$i]}"
    BASENAME=$(basename "$FILE")
    STEM="${BASENAME%.*}"
    OUTFILE="$OUTPUT_DIR/${STEM}.mp4"

    echo "[$((i+1))/$TOTAL] $BASENAME"

    # Skip already-H264 MP4s when converting in-place
    if [[ "${FILE,,}" == *.mp4 ]] && [[ "$INPUT_DIR" == "$OUTPUT_DIR" ]] && [[ -f "$FFPROBE" ]]; then
        CODEC=$("$FFPROBE" -v error -select_streams v:0 \
            -show_entries stream=codec_name -of default=nw=1:nk=1 "$FILE" 2>/dev/null)
        if [[ "$CODEC" == "h264" ]]; then
            echo "  → Skipped (already H.264)"
            SKIPPED+=("$BASENAME")
            continue
        fi
    fi

    # Handle filename collisions
    [[ -f "$OUTFILE" ]] && OUTFILE="$OUTPUT_DIR/${STEM}_converted.mp4"

    if "$FFMPEG" -y -i "$FILE" \
        -c:v libx264 \
        -crf "$CRF" \
        -preset fast \
        -c:a aac \
        -b:a 192k \
        -movflags +faststart \
        "$OUTFILE" \
        -loglevel error 2>/tmp/ffmpeg_err_$$.txt; then
        echo "  → Done: $(basename "$OUTFILE")"
        CONVERTED=$((CONVERTED + 1))
    else
        ERR=$(head -3 /tmp/ffmpeg_err_$$.txt 2>/dev/null)
        echo "  → FAILED: $ERR"
        ERRORS+=("$BASENAME")
    fi
    rm -f /tmp/ffmpeg_err_$$.txt
done

# ── Summary dialog ───────────────────────────────────────────────────────────
SUMMARY="Conversion complete!\n\n"
SUMMARY+="✅ Converted: $CONVERTED file(s)\n"
[[ "${#SKIPPED[@]}" -gt 0 ]] && SUMMARY+="⏭ Skipped (already H.264): ${#SKIPPED[@]}\n"

if [[ "${#ERRORS[@]}" -gt 0 ]]; then
    SUMMARY+="❌ Failed: ${#ERRORS[@]}\n"
    for e in "${ERRORS[@]}"; do
        SUMMARY+="  • $e\n"
    done
    osascript -e "display dialog \"$SUMMARY\" with title \"H.264 Converter\" buttons {\"OK\"} default button \"OK\" with icon stop" 2>/dev/null
else
    SUMMARY+="\nSaved to:\n$OUTPUT_DIR"
    info "$SUMMARY"
fi

# ── Reveal output folder in Finder ──────────────────────────────────────────
osascript -e "tell application \"Finder\" to reveal POSIX file \"$OUTPUT_DIR\"" 2>/dev/null || true
osascript -e "tell application \"Finder\" to activate" 2>/dev/null || true
