#!/bin/bash
# Generate 10 satirical leader caricatures in original-Amiga-inspired pixel style.
cd /home/petri-simolin/Projects/nuclearwar
: > /tmp/portraits.map
gen() {
  id="$1"; shift
  prompt="1990s Amiga video game pixel art bust portrait, satirical caricature of $1. Chunky visible square pixels, limited 32-color palette, bold black outlines, flat cel shading, head and shoulders only, exaggerated oversized head, flat solid medium-blue background, no text, no border, centered composition. $2"
  out=$(qwenlake gen image "$prompt" --size 1024*1024 --seed 7 --model qwen-image-3.0-pro 2>&1)
  path=$(echo "$out" | grep -o '\[artifact\] .*' | head -1 | sed 's/\[artifact\] //')
  echo "$id $path" >> /tmp/portraits.map
  echo "done $id -> $path"
}
gen raygun "Ronald Reagan" "Swept-back grey pompadour hair, broad warm grin, dark suit with red tie, raised eyebrow, weathered handsome face."
gen satcher "Margaret Thatcher" "Blonde helmet-like bouffant hair, pearl necklace, blue suit jacket, stern pursed smirk, iron lady expression."
gen castro "Fidel Castro" "Olive-green military cap, full bushy black beard, green uniform, cigar in mouth, squinting eyes."
gen khadaffy "Muammar Gaddafi" "Black curly hair, dark sunglasses, olive military uniform with gold medals, flamboyant purple scarf, smirking."
gen kookamamie "Ruhollah Khomeini" "Black turban, long white beard, black robes, stern deep-set eyes, furrowed brow."
gen mao "Mao Zedong" "Black swept-back hair, grey high-collar tunic suit, mole on chin, calm slight smile, round face."
gen farmer "Jimmy Carter as a peanut farmer" "Straw farmer hat, big toothy grin, brown hair, denim overalls over plaid shirt, friendly squint."
gen tricky_dick "Richard Nixon" "Black hair with widow's peak, heavy jowls, large nose, five-o'clock shadow, dark suit, forced awkward smile, hunched shoulders."
gen gorbecheef "Mikhail Gorbachev" "Bald head with port-wine birthmark on scalp, round face, grey suit, tired friendly smile, double chin."
gen ghanji "Mahatma Gandhi" "Bald head, round wire-rim glasses, white shawl over bare brown shoulder, gentle serene smile, thin frail frame, large ears."
echo ALL_DONE