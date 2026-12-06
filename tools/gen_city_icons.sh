#!/bin/bash
# Experiment: AI-generated city-tier icons (homage style test).
# Writes /tmp/city_gen.map (tier -> artifact path). Pixelate with tools/pixelate_city.py.
cd "$(dirname "$0")/.." || exit 1
: > /tmp/city_gen.map
STYLE="1990s Amiga video game pixel art icon, side view, flat limited palette of sand yellow, rust red, steel gray and sky blue, chunky hard-edged pixels, no anti-aliasing, no text, solid pure black background, subject centered and filling the frame."
gen() {
  local tier="$1" subject="$2"
  local out
  out=$(qwenlake gen image "$subject $STYLE" --size 1024*768 --no-extend 2>/dev/null | grep -o '/[^ ]*\.png' | tail -1)
  if [ -n "$out" ] && [ -f "$out" ]; then
    echo "$tier $out" >> /tmp/city_gen.map
    echo "done $tier -> $out"
  else
    echo "FAIL $tier"
  fi
}
gen tent "a small beige canvas ridge tent in the desert."
gen hut "a tiny round mud hut with a thatched cone roof."
gen cottage "a small suburban cottage with a red gable roof and one chimney."
gen mansion "a grand two-story white mansion with columns and a red roof."
gen metropolis "a dense cluster of gray skyscraper towers with lit windows."
gen crater "a smoking impact crater in cracked desert ground."
gen dome "a small city skyline under a transparent glass protective dome."
echo ALL_DONE