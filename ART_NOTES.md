# Art Direction & Portrait Ideas — Hex Card (*Infernal Ascent*)

## Style Guide
- **Cards & Portraits**: Authentic 16th-century Venetian Renaissance oil painting in the manner of **Jacopo Tintoretto** — coarse woven linen canvas, raw umber dark imprimatura ground, loose expressive brushwork, dramatic Mannerist chiaroscuro, **simplified with 1 lone focal figure** (no crowds, no modern digital game-art gloss, no text/borders).
- **Hex Board**: Calm, non-painterly **Carved Slate & Brass Inlay** (2.5D extruded basalt slabs, subtle per-tile luminance jitter, muted brass/Sin-tinted hairline borders, colorblind-friendly tactical overlays).

---

## Existing Card Art (`res://assets/card_art/`)
- `velvet_step.jpg` — *Velvet Step* (Lust)
- `bitter_feast.jpg` — *Bitter Feast* (Gluttony)
- `hellfire_cleave.jpg` — *Hellfire Cleave* (Wrath)
- `covetous_mirror.jpg` — *Covetous Mirror* (Envy)
- `midas_toll.jpg` — *Midas' Toll* (Greed)
- `iron_apathy.jpg` — *Iron Apathy* (Sloth)
- `crushing_inertia.jpg` — *Crushing Inertia* (Sloth)
- `crowns_decree.jpg` — *Crown's Decree* (Pride)

---

## Planned Unit & Monster Portraits (`res://assets/unit_art/`)
`unit.gd` and `player.gd` already render these automatically as circular brass/Sin-framed medallions when present (1:1 square, dark raw-umber background, centered head-and-shoulders bust):

- `hero_penitent.jpg` — Default *Penitent* player portrait (hooded pilgrim-penitent soul, warm candle glow from below)
- `enemy_imp.jpg` — Chaff enemies (*Whisper Imp*, *Cinder Wisp*, *Ash Husk*)
- `enemy_brute.jpg` — Standard / Elite enemies (*Ember Brute*, *Gilded Golem*, *Crimson Duelist*, etc.)
- `enemy_hubris.jpg` — Boss (*Hubris, Lord of Pride*)

*(Previous generation attempt hit HTTP 429 quota; retry after quota reset.)*

---

## Reactive Playable-Character Portraits (Dominant Sin Variants)
For each playable archetype (**Penitent**, **Heretic**, **Turncoat**), generate multiple portrait variants that **dynamically swap based on the dominant Sin in the player's deck** (or highest Sin count / Corruption):

- **Neutral / Balanced** — Calm, shadowed, faintly hopeful.
- **Lust** — Soft rose-gold candlelight, alluring/tempted gaze, loosened hood/drapery.
- **Gluttony** — Heavier posture, flushed warm tallow light, hollow hungry stare.
- **Wrath** — Harsh torchlight from the side, furrowed brow, clenched jaw, crimson reflections.
- **Envy** — Cool pale malachite-green rim light, narrow sideways glance.
- **Greed** — Warm tarnished-gold reflections on cheekbones, calculating squinting eyes.
- **Sloth** — Heavy drooping eyelids, cool moonlight, sunken hooded stillness.
- **Pride** — Slight upward head tilt, chin raised, aloof silver-violet rim light.

### Future Implementation Hook
- Count Sin occurrences across `GameStateNode.deck` (or blend with `GameStateNode.sin_counts`) via a helper like `GameStateNode.get_dominant_sin() -> int`.
- Resolve portrait path as `res://assets/unit_art/hero_<archetype>_<sin>.jpg`, falling back to `res://assets/unit_art/hero_<archetype>.jpg` or `hero_penitent.jpg` if a specific variant hasn't been painted yet.
- Also display the active portrait on the **Character Select** screen and a small **Hero Medallion** next to the HP/Status bar in combat so the player actually *watches* their soul transform over a run.
