#!/usr/bin/env bash
set -e

CLEAN_KEY=$(echo "$STREAM_KEY" | tr -d '[:space:]')
if [ -z "$CLEAN_KEY" ]; then
  echo "ERROR: YOUTUBE_STREAM_KEY khali hai!"
  exit 1
fi

sudo apt-get update
sudo apt-get install -y xvfb pulseaudio pulseaudio-utils ffmpeg xdotool

CHROME_BIN=$(command -v google-chrome-stable || command -v google-chrome || command -v chromium-browser || true)
if [ -z "$CHROME_BIN" ]; then
  sudo apt-get install -y chromium-browser
  CHROME_BIN=chromium-browser
fi

export XDG_RUNTIME_DIR=/tmp/runtime-runner
mkdir -p "$XDG_RUNTIME_DIR"
chmod 700 "$XDG_RUNTIME_DIR"

pulseaudio --start --exit-idle-time=-1 || true
sleep 1
pactl load-module module-null-sink sink_name=virt_sink sink_properties=device.description=Virtual_Speaker
pactl set-default-sink virt_sink

Xvfb :99 -screen 0 1280x720x24 -ac +extension GLX +render -noreset &
sleep 2

PULSE_SINK=virt_sink DISPLAY=:99 "$CHROME_BIN" \
  --no-sandbox \
  --disable-dev-shm-usage \
  --disable-gpu \
  --kiosk \
  --window-size=1280,720 \
  --window-position=0,0 \
  --autoplay-policy=no-user-gesture-required \
  --no-first-run \
  --disable-infobars \
  "https://cricket139.github.io/live-quiz/" &
sleep 6

DISPLAY=:99 xdotool mousemove 640 360 click 1
sleep 2

HOURS_VAL="${HOURS:-3}"
DURATION=$((HOURS_VAL * 3600))
echo "Starting YouTube Live for $HOURS_VAL hours ($DURATION seconds)..."

set +e
timeout "$DURATION" ffmpeg -y \
  -f x11grab -draw_mouse 0 -framerate 30 -video_size 1280x720 -i :99.0 \
  -f pulse -i virt_sink.monitor \
  -c:v libx264 -preset veryfast -b:v 2500k -maxrate 2500k -bufsize 5000k \
  -pix_fmt yuv420p -g 60 -keyint_min 60 \
  -c:a aac -b:a 128k -ar 44100 \
  -f flv "rtmp://a.rtmp.youtube.com/live2/$CLEAN_KEY"
EXIT_CODE=$?
if [ "$EXIT_CODE" -ne 0 ] && [ "$EXIT_CODE" -ne 124 ]; then
  echo "FFmpeg failed with exit code $EXIT_CODE"
  exit "$EXIT_CODE"
fi
