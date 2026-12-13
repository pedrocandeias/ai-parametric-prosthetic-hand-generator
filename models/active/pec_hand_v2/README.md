# PEC HAND 2.0 (platform copy) — experimental

- `pechandv2.scad` — **unmodified** copy of `openscad/pechandv2.scad` from
  <https://github.com/pedrocandeias/pechand>. Do not edit it here. Its upstream version, commit and
  SHA-256 are in `upstream.json`, written by the sync script.
- `pec_hand_v2.scad` — the platform wrapper: a copy of `../pec_hand/pec_hand.scad` (see its README
  for the derivations, colours and print layout). It differs in the file it includes, the native
  knuckle sweep (5° in 2.0) and the extra export group for the ten elastic-cord caps.
- `pec_hand_paint.scad` — copy of the PEC HAND one (built-in `color()` for the wrapper).

PEC HAND 2.0 keeps the mechanics of PEC HAND and changes what the hand looks like: no openings on
the back, covered joints, nails, rounded fingers with a curled tip, the thumb turned towards the
fingers, elastic cords in closed tunnels. Upstream calls it **work in progress**: its parameters
and parts may still change, and its checks are digital. See
[docs/pechand-v2.md](https://github.com/pedrocandeias/pechand/blob/main/docs/pechand-v2.md).
The platform marks it `experimental` (badge on the card and by the model name).

```bash
npm run pechandv2:check     # is GitHub main newer than this copy? (exit 1 = yes)
npm run pechandv2:update    # verify, copy, record in upstream.json
npm run pechandv2:verify    # verify the copy that is already here
```

Verification is the same as for PEC HAND: defaults identical to upstream in each variant, the
print layout identical to upstream's, colour names still used, and every numeric parameter at its
minimum and maximum in the four variants. After an update: CHANGELOG entry, version bump, commit
and deploy.

PEC HAND is an experimental bench prototype, not a medical device. Its repository has no
overall licence yet; it is included here by its author.
