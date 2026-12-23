# Pip comes alive: design

**Date:** 30 Nov 2026 · **Branch:** `maanvik/pip-alive` (from `maanvik/polish-sweep`) · **Status:** designed with the owner in chat on 30 Nov 2026, in four parts, each approved; the owner then asked for the plan ("ok write the plan"). **Amended while planning** (30 Nov to 5 Dec 2026): the bend and the faces were measured on his real picture, and some of §3's and §5's first numbers didn't hold. Each change is marked *(amended)* here and listed with its measurement in the plan's rulings (`docs/superpowers/plans/2026-11-30-pip-alive.md`). Nothing in §2, what the member sees, changed. Choices the owner didn't make are marked *(ruling)* and listed again in §8. Numbers marked *(start)* are starting values, tuned by eye in the simulator, always inside the limits in §2.1.

Builds on the syrup van design (`2026-11-26-syrup-van-design.md` §6) and Pip's films (`2026-11-29-pip-films-design.md`). Where they disagree about how Pip moves or looks, this spec wins. He no longer tips over as a whole, he naps standing up, and he falls out of the maple feet first instead of flipping over (syrup van §6.6, films §2.4).

## 1. What the owner asked for

- The request (brainstorm, 30 Nov 2026): "pip should be more loose and uk he should be able to move his head and other body parts and his ears move as his head does, also his face expressions change often and when he is doing animations"
- Owner's answers:
  - **Where:** "Both": home Pip, and Pip in the maple and the films.
  - **Faces:** Happy, Surprised, Sleepy / content and Cheeky, and "think like 2 more". Focused and Oops were added and shown on the faces sheet, which the owner approved ("yas yas", keeping the blush on Happy).
  - **Body:** arms swing, follow-through, bouncier body, looks around.
  - **How:** a cut-out puppet first. After seeing its head tilt: "omg this head tilt is so bad and so not smooth idc how much tokens it takes do something better man and like see if a alternate strategy works better". Two bends were prototyped; the owner chose "B, plus C for big moments": a smooth neck bend for everyday moves, and a spine curve for big moments.
  - **The cuts and limits:** "make sure its perfect … i accept ur limits".
  - **Each animation**, with the new nap and the new fall: "ok ok". **Testing:** "ok write the spec".
- Rules that still bind:
  - Pip is the concept picture's own pixels, never redrawn. Pieces are cut from it and the gaps behind them are filled in his own fur. Drawn overlays in his ink and fur are allowed, as the blink lids already are.
  - "remove pip doing rotation" (29 Nov 2026).
  - No camera ever shows past the picture's edge.

## 2. What the member sees

### 2.1 His body

All angles are clockwise in his own picture, which faces right as drawn; facing left mirrors him whole.

| Part | How it moves | Limit |
|---|---|---|
| Head | Tilts and nods about his neck. One smooth bend, no seam. | ±9° |
| Chest | Leans from the waist, in big moments only (§2.2). His feet stay planted. | ±4° |
| Near ear | Bends at its root, riding on his head. | ±14° |
| Far ear | Turns about its root, where the drawing already has a line, riding on his head. | ±14° |
| Arms | Each swings about its shoulder, bending at the root so it never comes apart. | ±25° |
| Tail | Sways about its root, bending at the root. | ±10° *(ruling)* |
| Eyes | Slide inside their pale patches. | Near eye 7 px; far eye 2.5 px across and 7 px up and down (close-up px) |
| Face | One of the composed faces (§2.3). | — |
| Squash and stretch | As today, from his feet, bigger on hops and landings. | Up to 14% squash and 8% stretch; the maple fall keeps its 25% squash |
| Feet | Today's steps and kicks (`PipFeet`). | As today |

- **He never tips over as a whole.** The whole-body turn is removed from his poses at home, in the films and in the maple, so nothing can bring it back. Props such as the basket, pail, ladle and leaves still turn.
- **He has no real head turn.** The drawing has one view of him, so he looks left and right with his eyes. Looking up or down adds a tilt of his head.
- Home Pip, Pip in the maple and Pip in the films are the same drawing at two sizes, so they share one description of his body.

### 2.2 How he moves

- **Three layers set his parts:**
  1. **Acts and films** set each part over time (§2.4 to §2.8).
  2. **Idle life**, when he isn't in an act:
     - Every 2–5 s his eyes move to a new spot: ahead, up at the maple, toward the pot, toward you, at the cat, or down. An eye move is quick, about 0.08 s, but never instant.
     - Every 4–8 s his head follows his eyes, 0.15 s behind, tilting up to ±6°. His ears perk or droop with it.
     - He breathes as today (1.2% at 3.4 s), and his head rises and falls with each breath (±0.5°).
     - His tail swishes and his ears flick as today.
     - His face changes now and then (§2.3).
     - *(ruling: the eyes-only glance every 2–5 s and the head every 4–8 s reconcile part 2's "every 4–8 s" with part 3's "every 2–5 s".)*
  3. **Looking around**, when he isn't in an act (all *(ruling)*, *(start)*):
     - **Your finger:** a touch on the picture within 400 of home's picture pixels of him, but not on him, makes him look at it for 1.5 s, eyes first, then his head.
     - **A falling leaf:** when one of home's falling leaves passes within 300 picture pixels of him, his eyes follow it. His head joins in when the leaf is above him. He does this at most once every 6 s.
- **Big moments use the spine curve** (the chest lean): looking up at the falling leaf in the leaf jump, catching it, the dance, the stretch before his nap, tipping the leaves into the big basket, and running. Running was added after part 2 *(ruling)*. Every other move bends only at his neck, and the chest stays at 0.
- **Follow-through:**
  - His ears, tail and arms, and his squash and stretch, follow where they should be like springs. They trail behind, overshoot a little, and settle within about 0.5 s.
  - His belly wobble when he stops is his squash and stretch springing back *(ruling: part 2 said "done by the same bend"; a whole-body squash spring reads the same at his size and needs no extra bone)*.
- **Hand-overs:**
  - When an act starts or ends, or he's picked up or let go, each part eases from where it was to where the new layer wants it, over 0.25 s *(ruling)*.
  - Faces dissolve as in §2.3. No part ever jumps.
- **The same moment always gives the same frame**, as today: everything is worked out from the time alone.

### 2.3 His faces

**How they're made**
- Each face is his own picture with one or two parts changed, the same way his blink is made today.
- Where an eye or his mouth changes, it's first covered in his own patch or muzzle colour, taken from clean fur at least 7 px away (the photo's colours bleed about that far around dark lines). The new shape is then drawn in his ink, at his own line width.
- Glancing moves his **real eyes** inside their pale patches, never past a patch's edge.
- Faces are drawn into his head before it bends, so they tilt, nod and turn with it and never slide off.

**What a face is made of**
- **Eyes**, each eye on its own: open (and looking somewhere), wide, half-closed, closed happy `^`, or closed soft `∪`. A wink is one `^` with the other eye open.
- **Mouth:** his own `:3`, an open smile, a small `o`, tongue out in the middle, tongue out at the side, or wobbly.
- **Extras:** brows (focused V, or worried), blush, a sweat drop.

**The faces**

| Face | Eyes | Mouth | Extras | When |
|---|---|---|---|---|
| As drawn | open | `:3` | — | Most of the time |
| Happy | `^ ^` | open smile | blush | Dancing, a catch, a session done, being set down |
| Surprised | wide | `o` | — | Tapped, picked up, a leaf drops close |
| Sleepy | half | `:3` | — | Evenings, before a nap |
| Content | `∪ ∪` | `:3` | — | Strolling, resting, asleep. Its eyes are also the blink. |
| Cheeky | near `^`, far open | tongue out | — | Basket leap, ladle twirl |
| Focused | open | tongue at the side | V brows | Raking, juggling, running, climbing |
| Oops | open | wobbly | worried brows, sweat drop | Ended early, a slip. Light, never sad. |

- Any face with open eyes can look anywhere: up at the maple or a leaf, right at the pot or at you.
- Faces mix freely. His yawn, for example, is `^ ^` eyes with an `o` mouth.
- Focused has open eyes, a V brow and his tongue at the side. That was version b on the sheet; the narrowed-eye versions looked bored or stern *(ruling)*.

**Blinks**
- Every 3–6 s on any face whose eyes are open, wide or half, each gap set by the time alone. A blink lasts 0.12 s, as today.
- The closed eyes are drawn where his eyes are looking.
- These regular blinks never land within 0.3 s of a face change. The blink inside an eye change (below) is part of that change.

**Changing faces**
- Mouths and extras dissolve over 0.1 s.
- A change between open kinds of eyes (open, wide, half) happens inside a blink: closed for 0.12 s, then the new eyes. Changes into or out of closed eyes (`^`, `∪`) dissolve over 0.1 s.
- Only one change happens at a time. Never a pop.

**Idle faces** *(start)*
- As drawn most of the time.
- Every 20–40 s a passing face: content for 2 s or cheeky for 1.5 s.
- In the evening (from the clock's evening phase until morning) *(ruling)*, a passing face comes every 12–25 s, and two times in three it's sleepy, for 3 s.

**Sizes**
- Every face is built twice: from the close-up for the maple and the films, and from home's picture for home.
- At home's normal zoom his eyes are about 6 phone pixels across, so faces read as shapes there. They're clearest in the maple and when you pinch in.

### 2.4 Walking, running, climbing, hops

**Walking** (strolls on the grass, the walk over to the cat, the walk home after ending early)
- **Feet:** the "real little steps" the owner picked, unchanged.
- **Body:** dips with a small squash as each foot lands and rises between steps. Today's 3° whole-body rock goes.
- **Head:** bobs about 0.06 s after his body (±1.5°) and tilts about 2° toward each stepping foot *(start)*. His ears bounce with each step and spring back.
- **Arms:** his near arm swings ±12° with his steps *(start)*. His far paw rests on his belly, or holds the basket.
- **Tail:** sways ±5° from side to side, a little behind his steps *(start)*.
- **Eyes:** look ahead where he's going. At each stop he looks round: eyes first, then his head (up to ±7°), his ears following.
- **Starting and stopping:**
  - His head tips back 2° for 0.15 s before the first step.
  - When he stops, his ears, tail and squash spring and settle.

**Running** (back to his spot when you let go, and the films' runs with the basket)
- Quicker steps and a bigger bob, as today.
- He leans into the run from the waist (chest about 3°), head up to look ahead.
- His ears stream back and flutter, his near arm pumps ±20°, his tail streams out, and his basket swings as today.
- Focused face with his tongue at the side, then happy when he gets there.

**Climbing** (up the maple in the start film, down it in the end film, and down the trunk when you drop him in it)
- His arms reach up in turn with his steps, and his head looks the way he's going (up to ±6°). Focused face.
- **Dropped in the maple:**
  - He hangs on with his arms up, feet kicking, looking down. Surprised face, then oops.
  - He climbs down, then leaps to the grass with his arms out and his ears up.
  - Today's 14° whole-body tilt in that leap goes.

**Hops, falls and landings**
- He crouches, then stretches as he takes off, with his ears and tail trailing. At the top his ears float up.
- He lands in a squash, his ears flop and spring back, and his belly wobbles.
- **A hard landing** ends in a quick head shake (about ±7° at 6 Hz for 0.4 s), with his ears flapping. This replaces today's whole-body shake.

### 2.5 The acts

| Act | Body | Faces |
|---|---|---|
| Tap (hop) | Crouch, hop, ears perk at the top, squash on landing. | Surprised, then happy |
| Juggle | His arms toss and catch in turn; his head and eyes follow the leaves. | Focused, then happy as he finishes |
| Leaf jump | He leans right back from the waist and looks up, his eyes following the leaf down. He crouches, jumps with his arms up, catches it and lands. Then a happy wiggle of his head and ears replaces today's whole-body rock. | Looks up; surprised as it drops close; happy on the catch |
| Nap | §2.8 | Sleepy, then asleep, then a blink awake |
| Basket | He leaps in and out upright. From inside he looks round with his head and eyes, not today's whole-body rock. The leaf on his head tilts with his head. | Cheeky wink going in; happy popping up |
| Ladle twirl | His paw turns the ladle; his head and eyes follow it round; a hop at the end. | Cheeky |
| Dance | He sways from the waist on the beat, bops his head, waves his near arm, flops his ears and wags his tail. His side steps and bounces stay as today. | Happy |
| Rake | His near arm pulls each stroke while his head looks down at the leaves. A proud hop at the end. | Focused, then content at the pile |
| Stroll | Walking (§2.4); at each stop he looks round. | Content |
| Potter | Walking; at the cat he looks down at it, and a heart pops up as today. | Content |

### 2.6 The films and the maple

- **Start film:**
  - He hops onto the bench (happy), takes his basket (cheeky) and runs off (focused).
  - He climbs the maple in three bounds, arms reaching (focused), and settles in the fork (content).
- **End film, finished session:**
  - He stands with his full basket (happy), climbs down (focused) and runs home with it (focused, as every run with the basket is).
  - He tips the leaves into the big basket, leaning in from the waist (a big moment; happy with the blush).
  - He rushes to the van, now happy, and hops up to his spot (content).
- **End film, ended early:**
  - The new fall (§2.8).
  - He picks up the empty basket, walks home (content) and hops up to his spot.
- **In the maple during a session** (`VanTreePipCollecting`):
  - His eyes and head follow each leaf as it comes down into his basket (head up to ±6°), instead of today's whole-body lean. Each catch gets a happy face for 0.6 s.
  - Between catches he has idle life: looks, blinks and breathing.
  - Calm still keeps him moving. Dimmed and Reduce Motion keep him still, as today.

### 2.7 Held and let go

- **Held:**
  - Upright, with no tilt or lean.
  - His eyes dart to a new spot every 0.6–1.2 s, his ears flutter and his arms paddle a little.
  - His feet kick and he wriggles, with his tail swishing, as today.
  - Faces: surprised, oops after 1.2 s of dangling, then happy when set down.
- **Let go:** today's way home (fall or cling, land, run, hops, settle), with the moves of §2.4. Happy when he reaches his spot.

### 2.8 The new nap and the new fall

**Nap** (14 s; a tap still wakes him from 12.7 s on, as today)

| Time | What happens |
|---|---|
| 0–0.9 s | He yawns and stretches (a big moment): arms up, chest back, `^ ^` eyes and an `o` mouth. |
| 0.9–1.8 s | He nods off: sleepy face, his head sinks forward (up to 9°), his ears droop, and he slumps a little. |
| 1.8 s until waking | Asleep, with `∪` eyes. Each breath lifts him a little (3% at 3.6 s, as today), and his head rises and falls with it. The Zs rise from his head. |
| Waking | His head pops up with a little overshoot, his ears perk, his eyes open with a blink, and he does today's little hop. |

He naps at his spot, where he stands. He no longer lies down beside the cat.

**Fall** (3.5 s, as long as today, so the spilt leaves land as they do now)

| Time | What happens |
|---|---|
| 0–0.25 s | A wobble before he goes: his head and arms wave. Surprised. |
| 0.25–1.05 s | He drops feet first along today's path to the grass, with no spin: arms up, ears trailing up, feet tucked. Wide eyes and an `o` mouth. |
| 1.05–1.35 s | He lands in today's big squash, with the dust, and his belly wobbles. |
| 1.35–2.4 s | He stands dazed: his head wobbles side to side, less and less. Oops face with the sweat drop. |
| 2.4–2.8 s | He shakes it off: a quick head shake, ears flapping. |
| 2.8–3.5 s | Content, at rest. |

The pail flies, tips over and spills exactly as today.

### 2.9 Reduce Motion, dimmed and calm

- **Reduce Motion:**
  - He stays still, as today: no moves, blinks, glances or springs.
  - His face still answers with a soft 0.25 s fade: happy for 1.5 s when you tap him, sleepy in the evening, otherwise as drawn.
  - This settles the clash between part 2, which kept the drawing's own face, and part 3, which said faces still change.
- **Dimmed:** still, with his face as drawn, as today.
- **Calm:** unchanged; Pip still moves.

## 3. How he's drawn

### 3.1 The bend

- **One shader for every layer.** A `[[stitchable]]` Metal distortion shader, `pipBend`, in `App/Features/Van/PipBend.metal`, is applied to each of Pip's layers with SwiftUI's `distortionEffect`. It works out where in his picture each drawn point comes from.
- **The forward bend** (his picture to the screen):
  1. **The layer's own limb**, for the tail, both ears and the arms: it turns about its root by its angle. The turn fades in across a soft band at the root, so the root never moves. *(amended: the near ear is a limb layer like the far ear. As a bone inside the head it folded his head at ±14°.)*
  2. **The body's bones**, the same for every layer:
     - the chest turns about the waist, weighted 0 at his feet up to 1 from his belly up;
     - the head turns about the neck, weighted 0 below the head seam up to 1 above it, across a soft band. *(amended)* The band widens away from the neck: it is the larger of 56 px and 0.6 × the point's distance from the neck, with 32% of it below the seam. Which side of the seam a point is on is found with a polygon test, never by comparing heights.
     - *(amended)* The tail takes the chest's bone but never the head's: its top lies behind his head, and with the head's weights it folded.
  - Bones blend linearly. Every weight is a smootherstep, so nothing has a crease.
- **The inverse:** for each drawn point the shader finds its source in 12 fixed-point steps *(amended: the prototype's 6 missed by up to 0.93 px at the limits; 12 miss by at most 0.08 px)*. If the accuracy test (§5.1) fails anywhere on him at the limits, the shader uses Newton steps instead: a 2×2 solve per pixel, 3–4 steps *(ruling)*. It didn't.
- **Inputs:**
  - points per close-up pixel;
  - the layer's corner in the close-up;
  - the chest and head angles;
  - which limb the layer is, and its angle (none for the body and head layers). Each limb's root, axis and band come from the generated geometry (§3.5).
- **Every layer gets the same body bend**, so his body and head can never come apart.
- **His face** is drawn into the head layer before the bend, so it moves exactly with the fur under it.
- **Around the bend:** mirroring (facing left), squash and stretch, size, lift and position are applied around the bent layers, as today.
- The bend runs only on Pip's own layers.
- The throwaway prototype is the local branch `maanvik/spike-pip-bend`. It stays local and is never merged; this is built fresh, tests first.

### 3.2 Layers

Cut once from the close-up (`pip-from-van.jpg`) and built at both sizes: home at half the close-up in `HOME_BOX`, and the maple in `PIP_BOX` at `PIP_SCALE`. Back to front:

1. **Tail:** its own limb bend about its root.
2. **Far ear:** its own limb bend about its root.
3. **Basket back** (when he carries it), as today.
4. **Far foot**, as today.
5. **Body:** everything that isn't in another layer, plus the fills (§3.3).
6. **Far arm:** a resting version (hanging, paw on his belly) and a reaching version (gripping). They cross-fade by `handOut` as today, and the arm swings about its shoulder. *(amended)* Each version is its own layer with its own limb geometry, because the resting arm hangs down while the reaching arm points out.
7. **Near foot**, as today.
8. **Near arm:** swings about its shoulder.
9. **Head:** everything above the head seam, with the face overlays. It's drawn over the arms so his head can pass in front of them.
10. **Near ear** *(amended)*: its own limb bend about its root, drawn over his head.
11. **Props and basket front**, as today.

- **New pieces:** `VanHomePip…` and `VanTreePip…` gain Body, Head, ArmNear, ArmFar, ArmFarOut, Tail, EarFar and EarNear. (`VanHomePipTail` is an old name that becomes the new tail layer.)
- **Retired:** `VanHomePip`, `VanHomePipRest`, `VanHomePipEar`, `VanHomePipLids`, `VanTreePip`, `VanTreePipRest`, `VanTreePipAlone` and `VanTreePipLids`.
- **Unchanged:** the feet pieces stay as they are.

### 3.3 Fills

Painted in his own fur, never by redrawing picture pixels:
- neck fur under the head layer, with his side lines carried up;
- his tail continuing behind his head and body;
- fur under each ear's root;
- body fur under each arm, with his belly's pale patch continuing under the near paw.

Fills go only where a moving layer can uncover them, and they're invisible at rest (§5.2).

### 3.4 Face art

- The art script builds the faces at both sizes, ported from the approved prototype. The prototype is kept, out of git, at `docs/screenshots/pip-rig/prototypes/faces.py`, with the sheets `faces.png` and `faces-at-size.png` beside it. Its geometry and colours are in Appendix A.
- **Covers:** a harmonic fill of each hole, solved from clean fur only.
  - The hole is the feature grown by 6 px, inside its patch or muzzle shrunk by 1 px.
  - Clean fur means inside the region, brighter than 150 and more than 2 px from any dark line. Everything else is ignored.
- **Shapes:** drawn in his ink at his line width, with round caps.
- **His real eyes** are ring stickers of his own pixels: solid to 4 px out from the eye *(amended: at 3 px one pixel missed the 12-level check by 0.2)*, fading to nothing at 6 px. They're moved with premultiplied bicubic sampling and clipped to their patch shrunk by 1 px.
- **Tongues** are drawn over the original, then his own mouth line is laid back on top, clipped to the tongue's outline.
- **Overlays:** each overlay is a small image cropped to the face window (close-up x 430–630, y 236–390). They stack inside the head layer, in this order:
  1. eye covers;
  2. eye shapes, or his moved real eyes masked to their patches;
  3. the mouth (cover plus shape);
  4. the tongue;
  5. brows;
  6. blush;
  7. the sweat drop.
- Eye overlays move with where he looks; covers don't. *(amended)* Everything that moves is masked to its eye's patch, or his wide far eye shows a few faint pixels past it at the edge of where he can look.
- A face mid-dissolve draws the covers both faces use once, whole, under both, so his own eyes never show through.

### 3.5 Geometry

In close-up pixels (`pip-from-van.jpg`). Home is close-up ÷ 2 + (940, 1310).

| Mark | Where |
|---|---|
| Neck pivot | (482, 398) |
| Waist pivot | (480, 600) |
| Near ear root | (430, 244.5); axis (−0.4871, −0.8734); its turn fades in from 4 px below the root to 34 px along the axis *(amended)* |
| Far ear root | (530.8, 218); axis (0.3575, −0.9339); band −4 to 34 px |
| Near shoulder | (417.5, 461); axis (0.6247, 0.7809); band −10 to 70 px |
| Far shoulder | Reaching: (573, 400), axis (0.9284, 0.3716), band −6 to 60 px. Resting: (581, 386), axis (0.041, 0.999), band −6 to 60 px. The axis follows the arm, not the normal of its 13 px cut *(amended)*. |
| Tail root | (314, 588); axis (0.1597, −0.9872); band −20 to 320 px |
| Near heel | (428, 693), as today |
| Head seam | (250, 360) *(amended: added, so nothing of him is near the seam's end)*, (330, 372), (388, 383), (413, 388), (430, 396), (450, 401), (475, 404), (500, 405), (520, 404), (538, 401), (560, 391), (580, 374), (598, 352), (606, 335), (660, 290) |
| Head band | The larger of 56 px and 0.6 × the distance from the neck, 32% of it below the seam *(amended)* |
| Chest band | Weight 0 at y 640, rising to 1 at y 470 |
| Face window | x 430–630, y 236–390 |

The art script is the one source of these numbers. It writes them into generated files for MapleCore (`PipBendGeometry.swift`) and for the shader (`PipBendGeometry.h`), each headed "Generated by Scripts/art/concept/pip_rig.py; do not edit." *(ruling)*. The plan's "Generated files" section has the file in full.

## 4. How it's built

### 4.1 MapleCore: pure, and tested first

- **`PipBody`** (new):
  - Fields: `head`, `chest`, `nearEar`, `farEar`, `nearArm`, `farArm`, `tail`, `gaze` and `face`.
  - The limits of §2.1 as constants, `rest`, and `clamped()`. The app always draws `clamped()`, and tests check that no act ever needs it.
- **`PipFace`** (new):
  - Its parts: eyes (near, far), mouth, brows, blush, sweat.
  - The named faces of §2.3.
  - A mix of the face it's leaving, the face it's going to, and how far through it is.
  - A face track: keyed faces over an act's time, with the blink and change rules of §2.3 applied.
- **`PipBend`** (new): a plain copy of the shader's maths: the forward bend, and the source of a drawn point. Used by the tests.
- **`PipSpring`** (new):
  - A spring follows a target. It's worked out over the last 0.8 s of the target in fixed steps, starting in step with the target, so a frame needs only the time *(ruling)*.
  - Springs read only the body's targets, never props, so a frame stays cheap.
- **`PipIdle`:** rewritten for the looks, breathing, faces and blinks of §2.2 and §2.3.
- **`PipAttention`** (new): what he looks at, from touches and home's falling leaves.
- **`PipHomePose`:**
  - `body: PipBody` replaces `tail`, `ear` and `asleep`.
  - `turn` is removed.
- **`PipAct`, `Walk`, `PipCarry`, `PipLeg`:** set the body and the faces as in §2.4 to §2.7; the nap is rewritten as in §2.8. Each act's body can be asked for on its own, without its props.
- **`PipStage`:**
  - The layers and the 0.25 s hand-overs.
  - The evening and recent touches as inputs.
  - The Reduce Motion faces.
- **The maple:**
  - `TreePipPose`: `body` replaces `lean`.
  - `PipPose` loses `turn`, and `PipFall` becomes the new fall.
  - `PipBasket.Catch`: what his eyes and head follow, instead of `lean`.
- **`PipWalk`** is removed with its tests. Since the films it has been used only by those tests *(ruling)*.

### 4.2 The app

- **`PipBend.metal`:** the shader, with the generated geometry header.
- **`VanPipLayer`:** draws home Pip's layers through the bend, with the face overlays in the head layer, where he looks, and the dissolves.
- **`VanTreePipFigure`** and **`VanTreePipCollecting`:** the same for Pip in the maple, without today's whole-body rotation.
- **`VanFilmStage`:** draws film Pip with his body.
- **`VanHomeView`:**
  - Hands recent touches and the evening to `PipStage`.
  - Shows the Reduce Motion faces through a state change with a 0.25 s fade, since its timeline is paused then.
- **New DEBUG launch arguments**, documented in `docs/debug-launch-arguments.md`:
  - `-MapleDemoPipFace <face>` holds a face.
  - `-MapleDemoPipPose limits` steps through the limit poses for the GPU check (§5.3); a number, 0 to 8, holds one of them *(amended)*.
  - *(amended)* `-MapleDemoTap <x>,<y>` taps home's picture and `-MapleDemoZoom <zoom>` opens home pinched in on Pip, because the simulator's tools can't tap or pinch.
- Decisions go into `docs/decisions.md` as they're made.

### 4.3 The art (`Scripts/art/concept/`)

- **`build_concept_art.py`**, through two new modules, `pip_rig.py` and `pip_faces.py`:
  - Cuts the layers of §3.2 at both sizes.
  - Paints the fills.
  - Builds the faces.
  - Writes the generated geometry files.
- **The art checks** (§5.2) run at the end of every build. Any failure stops it.

### 4.4 Build setup

- The shader needs Xcode's Metal toolchain, once per Mac (about 840 MB):

  ```bash
  xcodebuild -downloadComponent MetalToolchain
  ```

- `CLAUDE.md`'s "Build and test" gains one line saying so.

## 5. Testing and acceptance

### 5.1 Swift tests, written before the code

- **Every act, film, idle moment and hold**, sampled at 120 frames a second:
  - every part stays inside its limits, and his eyes inside their patches;
  - he never tips over as a whole, and never leans while held;
  - the chest is 0 outside the big moments of §2.2;
  - no part jumps between two frames, including where one act hands over to the next and the moment he's picked up or let go;
  - every act starts and ends exactly at rest;
  - the same moment gives the same frame: every pose is worked out from the time alone, with nothing stored between frames.
- **Walk:**
  - Within 0.5 s of each stop, his ears, tail and arms are within 0.5° of rest, and his squash within 0.3%.
  - His head's bob comes after his body's.
- **Faces:**
  - Each act shows its faces in the order of §2.5 to §2.8.
  - A regular blink never lands within 0.3 s of a face change.
  - Only one change happens at a time.
  - Changes between open kinds of eyes happen inside a blink.
- **The bend's maths** (`PipBend`):
  - At rest it moves nothing.
  - At every limit, alone and combined, the source it finds for a point bends back to that point within 0.1 px, everywhere on him.
  - It never folds his picture over itself: at every limit its local stretch (the Jacobian determinant) stays above 0.4 *(amended from 0.5: the worst measured is 0.42, at the far arm's root, with nothing folded)*.
- **Reduce Motion:** the scene is at rest, its face is as §2.9 says, and nothing moves.

### 5.2 Art checks, which stop the build

- At rest, his layers put back together match the drawing exactly, at both sizes.
- Every limit, alone and combined, leaves 0 see-through pixels inside his outline. This also catches the two hairline cracks the cut-out test found at the ear root and the chin.
- **Faces:**
  - "As drawn" is exactly the picture.
  - His real eyes laid back over their covers match the picture within 12 levels, with 0 pixels off by more.
  - Covers carry no tint: each cover's average colour is within 4 levels of the clean fur touching it *(amended from 3: his far patch is shaded top to bottom, which puts its cover 3.2 off)*.
  - Drawn lines stay inside his patches and muzzle.
  - His eyes stay inside their patches at every gaze limit.

### 5.3 In the simulator

- Every act and film, plus held and let go, is recorded as video and checked frame by frame, because still screenshots can hide a pop.
  - Checked at home's normal zoom, zoomed in, and in the maple.
  - The DEBUG arguments used: `-MapleDemoPip`, `-MapleDemoFilm`, `-MapleDemoDrop`, `-MapleDemoPipFace`, `-MapleDemoTap` and `-MapleDemoZoom`.
- No dropped frames with the bend on. *(amended)* This is counted in the simulator against today's build: frames a sixtieth of a second apart that are exactly the frame before. The simulator draws with the Mac's GPU, so a real phone is the owner's to check.
- **The GPU check:** `-MapleDemoPipPose limits` screenshots must match the art script's own renders of the same poses.
- **Side-by-side clips for the owner**, today and new: the walk, the nap, the fall and the leaf jump, in `docs/screenshots/pip-alive/`.
- **Done means:**
  - all tests pass;
  - the art checks pass;
  - zero warnings;
  - the recordings show every animation as described here;
  - the owner has the clips.

## 6. Not in this

- New drawings of Pip, such as a real head turn, lying down or sitting.
- Sound.
- New acts, or changes to when acts play (`PipDirector`), how long they last, or the films' timings. The nap's content and the fall's moves are the only exceptions.
- Picking Pip up in the maple during a session.

## 7. Risks

- **The inverse at the limits:** six fixed-point steps may not settle where a big angle meets a narrow band, at the arms' roots or the ends of the head seam. The 0.1 px and no-fold tests find this, and the Newton fallback fixes it. The band can also be widened, as long as the at-rest check still passes. *(Settled while planning: twelve steps and the wider head band pass both tests on his real picture.)*
- **Hairline cracks** at the far ear's root. The crack check finds them, and the fills cover them.
- **Faces at home's normal zoom** read as shapes only. That's accepted, and they're clearest zoomed in.

## 8. Rulings (choices the owner didn't make)

1. Focused and Oops are the "2 more" faces. Focused is version b: open eyes, V brows, tongue at the side.
2. The tail's limit is ±10°.
3. The belly wobble is a whole-body squash spring, not its own bend.
4. Idle glances: eyes every 2–5 s, head every 4–8 s.
5. Running joins the big moments (a chest lean of about 3°).
6. Hand-overs between layers take 0.25 s.
7. Looking around: a finger within 400 px, a leaf within 300 px, at most once every 6 s.
8. Evening, for sleepy faces, runs from the clock's evening phase until morning.
9. Reduce Motion: still, with face changes as fades only (§2.9).
10. Springs are worked out over a 0.8 s window, so frames stay time-pure.
11. The inverse falls back to Newton steps if the fixed-point steps aren't accurate enough.
12. The art script is the one source of the bend's geometry, generated into Swift and Metal.
13. `PipWalk` is removed; it has been unused since the films.
14. *(amended)* The changes measurement forced on §3 and §5 (the near ear as a layer, the head's band, the polygon seam test, the tail's bones, twelve inverse steps, the limb bands, the 0.4 stretch, eyes solid to 4 px, the covers' 4 levels, the masked eye overlays) and the rulings made while writing the tasks are listed, each with its cost if wrong, in the plan's two rulings sections.

## Appendix A: face geometry and colours (close-up px)

From the approved prototype (`docs/screenshots/pip-rig/prototypes/faces.py`).

**Regions**
- **Near eye:** centre (489.4, 316.9), box x 480–499 × y 304–329. Its patch is x 462–517 × y 284–339.
- **Far eye:** centre (571.1, 300.9), box x 562–580 × y 288–313. Its patch is x 556–587 × y 270–321, which leaves only 3–5 px beside the eye.
- **Nose and mouth** are one dark shape: nose at y ≤ 341, mouth at y ≥ 342. The mouth's stem is at x 552–553, down to about y 351.
- **Muzzle:** the pale area around (520, 352), less the nose grown by 1 px.
- **Dark:** luma below 72. **Clean fur** for covers: luma above 150.

**Line widths**
- Eye arcs 5.4 (near), 5.0 (far)
- Lid lines 5.2
- Brows 5.4
- Open-mouth outline 5.0
- `o` 4.4
- Tongue outline and stem 4.0
- For comparison, his own mouth line is about 6 px wide at 50%.

**Colours (RGB)**
- Eye ink (48, 19, 12); line (40, 15, 7)
- Mouth inside (112, 38, 30)
- Tongue (226, 112, 102); tongue line (176, 70, 64)
- Blush (236, 116, 100), at 55% with a 1.2 px blur
- Sweat (176, 218, 238)

**Shapes**
- **Closed eyes**, with half-width w = 10.5 (near) or 8.6 (far):
  - `^`: (cx−w, cy+4), (cx−0.55w, cy−2.6), (cx, cy−4.6), (cx+0.55w, cy−2.6), (cx+w, cy+4)
  - `∪`: (cx−w, cy+0.5), (cx, cy+6.5), (cx+w, cy+0.5)
- **Wide eyes:** near ellipse rx 12.4, ry 15.6, centred 1.2 px above the eye; far rx 11.0, ry 14.6.
- **Half lids:**
  - Covered above the lid line within ellipses (13.5, 17.5) near and (12.0, 16.5) far.
  - Lid line, near: (nx−12.5, ny−1.5), (nx, ny+2.2), (nx+12.5, ny−1.5); the far eye likewise.
- **Brows:**
  - Focused, near: (473, 282), (487, 284.5), (501, 290); far: (559, 282.5), (570, 277), (581, 271.5).
  - Worried, near: (473, 290.5), (487, 285), (501, 280); far: (558.5, 271.5), (570, 275.5), (581.5, 281).
- **Mouths:**
  - **Open smile:**
    - a `w` top over a U bottom: (573, 347.5), (571, 357), (564, 365.5), (553, 369), (541, 367.5), (532, 361), (529, 352.5);
    - filled with the mouth's inside, with a tongue ellipse at (553, 369), rx 12, ry 7.5, clipped to the mouth;
    - stem from (552.4, 341.5) to (552.6, 350.5).
  - **`o`:** at (551.5, 357), rx 6.4, ry 7.4.
  - **Wobble:** (533.5, 357.5), (540.5, 353.5), (547.5, 358), (554.5, 353.5), (561.5, 358), (567.5, 354.5).
- **Tongues:**
  - **Out (cheeky):** (546.5, 356.5), (545, 363.5), (548.5, 370), (555.5, 371), (561, 366), (560.5, 357.5), with a groove from (553.4, 359.5) to (553.6, 366).
  - **At the side (focused):** (534.5, 358), (529.5, 358.5), (525, 362), (525, 367.5), (530, 369.5), (535, 366), (537, 360.5).
- **Blush:** ellipses at (470, 351), 10.5 × 5.6, and (589.5, 336), 7 × 4.6.
- **Sweat drop:** a teardrop at (607, 266), with a 2.8 outline and a white highlight.
- **Gaze, examples:** looking up moves the near eye (−6, −7) and the far eye (−2, −7); looking right moves the near eye (6, 1) and the far eye (2.5, 1).

## 9. Amendments, 15 December 2026

After an audit of everything Pip does (5 December 2026), the owner ruled: "fix all 4, centre him on trunk". These rules add to the sections above and win where they differ.
### Paws

- Anything Pip holds, throws or catches is at one of his paws, where the bend puts that paw. In tests it is within
  6 picture pixels of the paw.
- Juggling, each leaf starts in his near paw, goes up from it, comes down into his far paw, is passed back low, and
  ends in his far paw.
- He lets go of the ladle when he needs both paws (juggling, dancing) and whenever his feet leave the ground.
- A caught leaf comes down into his raised paw with no jump, and is put away before he turns round.
- He holds the rake at the top of its handle, clear of his face. Twirling the ladle, his paw moves with it and its
  bowl never crosses his face.
- His far arm is one arm: the hanging one fades out exactly as the reaching one fades in.

### Ground

- He stands only on what is solid in the picture: the top of the lawn, the van's floor, the bench, the worktop and
  the two crates on the van's roof. Never on the dark face under the lawn's lip, the cat, or the edge of the door or
  the wall.
- Every act's stops, and every prop that lies on the ground, are on the lawn's top.
- Let go on or above the bench, the worktop or a roof crate, he lands there, waits a moment, then jumps down and
  goes home the usual way. Let go over the cat, he comes down beside her.
- On his way home he never leaves the lawn or cuts a corner of the van, the bench or a crate.
- The lawn and the solid things are data in MapleCore, checked against the picture's pixels by a script.

### Reaches

- Whenever the small basket changes hands he bends and his paw comes out first, and it changes hands exactly where
  it stands.
- Tipping it into the big basket, he lifts it over the rim, it is drawn in front of him, and the leaves leave its mouth.
- After a session ends early the fallen basket lies empty, and turns upright into his paw as he bends to it.

### Climbing, faces and eyes

- At home and in the films he climbs the middle of the trunk's bark, upright, both paws up and reaching in turn.
  Nothing is redrawn.
- A face shows for at least 0.35 seconds or not at all, so it never flickers when he is set down near his spot.
- He never looks round with his eyes shut, and never looks at or smiles for something that is not drawn.
- From one move to the next, no part of him jumps between two frames.
