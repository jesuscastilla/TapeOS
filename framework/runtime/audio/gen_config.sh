#!/bin/sh
# Generate ALSA audio HAL configuration dynamically from /proc/asound and /proc/bus/input/devices.
# Supports legacy HDA, Intel/AMD SOF & SoundWire, and desktop motherboards (Front/Rear/Line Out jacks)
# paired with dedicated NVIDIA/AMD/Arc GPUs.
set -e
T=$1; DEFX=$2; OUT=$3; AC=$4; CID=$5; CNAME=$6
ASOUND=${ASOUND:-/proc/asound}; INPUTS=${INPUTS:-/proc/bus/input/devices}
O=$OUT/$AC

sedi() { f=$1; shift; sed "$@" "$f" > "$f.tmp" && mv "$f.tmp" "$f"; }
esc() { printf '%s' "$1" | sed 's/[\\/&]/\\&/g'; }
CN_E=$(esc "$CNAME"); CID_E=$(esc "$CID")

rm -rf "$O"; mkdir -p "$OUT"; cp -r "$T" "$O"
for f in "$O"/*.xml; do sedi "$f" -e "s/HDA Intel PCH/$CN_E/g" -e "s/PCH/$CID_E/g"; done
sed "s/<soundcard>PCH/<soundcard>$CID_E/; s#hda-pch#$AC#" "$DEFX" > "$OUT/audio_default.xml"

CARDNO=$(sed -n "s/^ *\([0-9][0-9]*\) \[$CID_E *\].*/\1/p" "$ASOUND/cards" 2>/dev/null | head -n 1)
APB=; SPK=; ACP=; DMIC=; DMIC16=; HDMI=
if [ -n "$CARDNO" ] && [ -f "$ASOUND/pcm" ]; then
  eval "$(awk -v card="$CARDNO" '
    function lc(s) { return tolower(s) }
    /^[0-9]+-[0-9]+:/ {
      split($1, a, "-"); if (a[1] + 0 != card + 0) next
      dev = a[2] + 0
      line = $0; sub(/^[0-9]+-[0-9]+: */, "", line)
      n = split(line, f, " : "); low = lc(f[1] " " f[2])
      pb = (line ~ / : playback [1-9]/); cp = (line ~ / : capture [1-9]/)
      if (low ~ /deep ?buffer|echo|loopback|bluetooth|offload|reference|(^| )(sco|hfp|a2dp)( |$)/) next
      if (pb && low ~ /hdmi|displayport|idisp/) { hdmi = hdmi " " dev; next }
      if (cp && !pb && low ~ /dmic/) { if (low ~ /16 *khz|16k/) { if (d16 == "") d16 = dev } else if (dm == "") dm = dev; next }
      if (pb && sp == "" && low ~ /(^| )speaker/) { sp = dev; next }
      if (pb && apb == "") apb = dev
      if (cp && acp == "") acp = dev
    }
    END { printf "APB=%s; SPK=%s; ACP=%s; DMIC=%s; DMIC16=%s; HDMI=\"%s\"\n", apb, sp, acp, dm, d16, hdmi }
  ' "$ASOUND/pcm")"
fi
[ -n "$DMIC" ] || DMIC=$DMIC16
IMIC=${DMIC:-$ACP}
H1=; H2=; H3=; i=0
for d in $HDMI; do i=$((i+1)); [ $i = 1 ] && H1=$d; [ $i = 2 ] && H2=$d; [ $i = 3 ] && H3=$d; done

has() { [ -f "$INPUTS" ] && grep -qxF "N: Name=\"$1\"" "$INPUTS"; }
HPJ=; MICJ=; COMBO=
for n in "$CNAME Headphone Mic" "$CNAME Headset Jack" "$CNAME Headset"; do has "$n" && { COMBO=$n; break; }; done
if [ -n "$COMBO" ]; then HPJ=$COMBO; MICJ=$COMBO; else
  # Never map desktop rear "Line Out" speaker jacks to <Headphone><JackDev>; otherwise dras /
  # WiredAccessoryManager reports permanent wired headphones whenever speakers are plugged in.
  for n in "$CNAME Headphone" "$CNAME Headphones" "$CNAME Front Headphone"; do has "$n" && { HPJ=$n; break; }; done
  for n in "$CNAME Headset Mic" "$CNAME Mic" "$CNAME Front Mic" "$CNAME Rear Mic"; do has "$n" && { MICJ=$n; break; }; done
  [ -z "$MICJ" ] && [ -n "$HPJ" ] && MICJ=$HPJ
fi

if [ -n "$APB" ]; then
  awk -v cid="$CID" -v cn="$CNAME" -v apb="$APB" -v spk="$SPK" -v acp="$ACP" -v imic="$IMIC" -v hpj="$HPJ" -v micj="$MICJ" \
      -v h1="$H1" -v h2="$H2" -v h3="$H3" '
    function setpcm(dev) { sub(/hw:[^<,]*,[0-9]*/, "hw:" cid "," dev) }
    function setjack(name) { sub(/>[^<]*</, ">" name "<") }
    /^[ \t]*<(Speaker|Headphone|InternalMic|Mic|HDMI1|HDMI2|HDMI3)>/ {
      sec = $0; sub(/^[ \t]*</, "", sec); sub(/>.*/, "", sec); drop = 0
      if (sec == "HDMI1" && h1 == "") drop = 1
      if (sec == "HDMI2" && h2 == "") drop = 1
      if (sec == "HDMI3" && h3 == "") drop = 1
    }
    sec != "" && /<PlaybackPCM>/ {
      if (sec == "Headphone") setpcm(apb)
      if (sec == "Speaker") setpcm(spk != "" ? spk : apb)
      if (sec == "HDMI1") setpcm(h1); if (sec == "HDMI2") setpcm(h2); if (sec == "HDMI3") setpcm(h3)
    }
    sec != "" && /<CapturePCM>/ {
      if (sec == "InternalMic" && imic != "") setpcm(imic)
      if (sec == "Mic" && acp != "") setpcm(acp)
    }
    sec != "" && /<JackDev>/ {
      if (sec == "Headphone" && hpj != "") setjack(hpj)
      if (sec == "Mic" && micj != "") setjack(micj)
      if (sec == "HDMI1") setjack(cn " HDMI/DP,pcm=" h1)
      if (sec == "HDMI2") setjack(cn " HDMI/DP,pcm=" h2)
      if (sec == "HDMI3") setjack(cn " HDMI/DP,pcm=" h3)
    }
    { if (!drop) print }
    /^[ \t]*<\/(Speaker|Headphone|InternalMic|Mic|HDMI1|HDMI2|HDMI3)>/ { sec = ""; drop = 0 }
  ' "$O/audio_config.xml" > "$O/audio_config.xml.new" && mv "$O/audio_config.xml.new" "$O/audio_config.xml"
fi

sedi "$O/mixer_paths.xml" \
  -e '/name="Master Playback Volume"/{' -e p -e 's/name="Master Playback Volume" value="[^"]*"/name="Speaker Playback Volume" value="87 87"/' -e p \
  -e 's/name="Speaker Playback Volume"/name="Headphone Playback Volume"/' -e p \
  -e 's/name="Headphone Playback Volume"/name="Front Playback Volume"/' -e p \
  -e 's/name="Front Playback Volume"/name="Surround Playback Volume"/' -e '}' \
  -e '/name="Speaker Playback Switch"/{' -e p -e 's/name="Speaker Playback Switch"/name="Bass Speaker Playback Switch"/' -e p \
  -e 's/name="Bass Speaker Playback Switch"/name="Front Playback Switch"/' -e p \
  -e 's/name="Front Playback Switch"/name="Line Out Playback Switch"/' -e '}' \
  -e '/name="Capture Switch"/{' -e p -e 's/name="Capture Switch"/name="Mic Capture Switch"/' -e p \
  -e 's/name="Mic Capture Switch"/name="Headset Mic Capture Switch"/' -e '}'

echo "pcm map: card=${CARDNO:-?} playback=${APB:--} speaker=${SPK:-${APB:--}} capture=${ACP:--} dmic=${DMIC:--} hdmi=${HDMI:--}; jacks: hp='${HPJ:--}' mic='${MICJ:--}'"
