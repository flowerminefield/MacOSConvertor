# H.264 Converter
Batch converts video files to H.264 MP4 using a bundled FFmpeg binary.
No installation or package manager required.

────────────────────────────────────────────────────────────────────
FIRST-TIME SETUP (do this once)
────────────────────────────────────────────────────────────────────

1. Download the static FFmpeg binary for macOS:

   Apple Silicon (M1/M2/M3/M4):
   https://evermeet.cx/ffmpeg/
   → Download "ffmpeg" and "ffprobe" (static builds)

   Intel Mac:
   https://evermeet.cx/ffmpeg/
   → Same site, the builds are universal or check the archive for x86_64

2. Place the downloaded "ffmpeg" and "ffprobe" files into THIS folder
   (the same folder as convert.sh), so it looks like:

   h264_converter/
   ├── convert.sh
   ├── ffmpeg        ← goes here
   ├── ffprobe       ← goes here
   └── README.txt

3. Open Terminal and run this once to allow the script to execute:

   chmod +x /path/to/h264_converter/convert.sh

   (drag the convert.sh file onto Terminal after typing "chmod +x "
    to fill in the path automatically)

────────────────────────────────────────────────────────────────────
RUNNING IT
────────────────────────────────────────────────────────────────────

Double-click convert.sh — or in Terminal:
   ./convert.sh

On first run, macOS may block ffmpeg with a security warning.
The script will prompt you to approve it. If you get a popup saying
"ffmpeg cannot be opened", go to:
   System Settings → Privacy & Security → scroll down → click Allow

────────────────────────────────────────────────────────────────────
WHAT IT DOES
────────────────────────────────────────────────────────────────────

1. Asks you to pick an input folder
2. Asks you to pick an output folder (can be the same folder)
3. Asks for quality (CRF 18 = high quality, 23 = balanced, 28 = smaller)
4. Converts all videos it finds (mp4, mkv, avi, mov, wmv, flv, webm,
   ts, m4v, mpg, mpeg, 3gp)
5. Shows a summary and opens the output folder in Finder

Progress is shown in Terminal while it runs.
The output folder opens in Finder when done.

────────────────────────────────────────────────────────────────────
SENDING TO SOMEONE
────────────────────────────────────────────────────────────────────

Zip the whole h264_converter/ folder (with ffmpeg and ffprobe inside)
and send it. The recipient just needs to chmod +x convert.sh once,
then they can run it. No installs needed.

Note: the ffmpeg binary from evermeet.cx is ~70MB, so the zip will
be around that size.
