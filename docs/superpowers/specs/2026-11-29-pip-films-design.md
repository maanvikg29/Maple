# Pip's films and Pip in your hand: design

**Date:** 29 Nov 2026 · **Branch:** `maanvik/pip-films` (stacked on `maanvik/van-receipt`) · **Status:** owner said "ok do all of this and get back to me" (29 Nov 2026), so this was written and built in one go. Every choice below that the owner didn't make is marked *(ruling)* and listed again in the hand-back.

Builds on the syrup van design (`2026-11-26-syrup-van-design.md` §6.5 to §6.7, §10).

## 1. What the owner asked for

- "now we need animations of pip carrying the basket to the tree and climbing when session started and when session ends pip carrying the basket back to the van all of these should be cinematic transitions and animations"
- "make it so u can pick up pip and drag him anywhere even on the tree and he can climb back down or whatever and he returns to his main spot the the entrance of the van like rushes there with his cute legs"
- Owner's answers (29 Nov 2026):
  - **A** for the end: one unbroken film, then the summary (the receipt), as spec §6.7 already said.
  - **A** for the legs: real little steps. His two feet are cut out of the concept picture as their own pieces, like his tail and ear, so they patter when he runs and kick when he's held.
- The rule that still binds: Pip, the van and the maple are the concept picture's own pixels, never redrawn. Pieces are cut out of it, and the gaps behind them are filled. Drawn props (the wicker basket, hearts, leaves) are allowed.

## 2. What the member sees

### 2.1 Pip's basket lives on the bench *(ruling)*

His small wicker basket (the one he fills in the maple, `VanTreeBasket…`) sits on the bench outside the van's door whenever he is home. He takes it when a session starts and puts it back when he comes home.

### 2.2 The start film (about 9 s)

It plays when a session starts from the clock. The session is already running underneath, and its timer counts from Start.

| Time | Shot |
|---|---|
| 0–0.5 s | The clock gives way to home, at home's usual framing. |
| 0.5–1.0 s | Pip hops from his spot onto the bench. |
| 1.0–1.6 s | He crouches, takes the basket into his paw and gives a little bounce. |
| 1.6–2.2 s | He hops down onto the doormat, facing left. |
| 2.2–4.4 s | He runs left along the front of the crates, feet pattering and basket swinging. The camera follows a little, then rises and closes in on the maple's canopy. He leaves the bottom of the frame. |
| 4.4–5.1 s | **Match dissolve**: the home picture's canopy is the maple scene's canopy pixel for pixel, so the van melts away into the meadow while the maple holds still. |
| 5.1–6.6 s | In the maple scene the camera eases back to the scene's own framing. Pip runs in from the right, still moving left, to the foot of the trunk. |
| 6.6–8.2 s | He climbs in three bounds, leaning into the trunk, feet scrabbling between bounds, up to the fork. |
| 8.2–9.0 s | He turns to face us and settles with the basket, in exactly the session screen's pose. The session's words fade in. |

Pip is off screen through the dissolve on purpose: the van picture and the maple scene draw him at different sizes (260 px and 354 px).

### 2.3 The end film: a finished session (about 9.5 s)

| Time | Shot |
|---|---|
| 0–0.5 s | The maple scene at its own framing. The session's words fade out; Pip stands up at the fork with his full basket. |
| 0.5–1.7 s | He climbs down in three bounds. |
| 1.7–2.7 s | He runs right, out of the frame. The camera rises and closes in on the canopy. |
| 2.7–3.4 s | Match dissolve back to the van picture. |
| 3.4–4.4 s | The camera comes down and back to home's framing. Pip runs in from the left edge of the grass, still moving right. |
| 4.4–6.0 s | He stops beside the big leaf basket, lifts his basket over its mouth and tips it: the leaves tumble in, and the leaf counter at the top ticks up. |
| 6.0–8.6 s | He rushes home along the front of the crates to the doormat. |
| 8.6–9.5 s | He hops onto the bench, sets the basket down, hops up to his spot and faces right. Then the summary fades in over him. |

### 2.4 The end film: a session ended early (about 9 s)

- He tumbles out of the maple and the basket spills, as today (`PipFall`).
- He sits up, walks to the basket and picks it up, empty.
- He walks off to the right, slower than the finished film's run.
- Dissolve to home. He walks in from the left and goes home along the same path.
- There's no tipping and the counter doesn't change: an early end loses its leaves.
- He sets the empty basket on the bench and hops up to his spot.

### 2.5 Rules for the films

- **Once each:**
  - The start film plays once per session (`van.filmedStart`), and only within 12 s of the session's start, so a relaunch mid-session goes straight to the maple.
  - The end film plays once per session, using the existing `van.walkedBack` key. It replaces `VanTreeMomentView`.
- **Skipping:** a tap anywhere skips to the film's last frame.
- **Reduce Motion:** no film. The screens cross-fade as they do today.
- **Evening sessions:** no films; they keep today's fade *(ruling)*.
- **After the summary:** Done goes home, where Pip does today's dance (`van.dancedFor`).
- **The counter:** in the end film it shows the leaves from before the session, then the total once the basket is tipped.

### 2.6 Home while a session runs *(ruling)*

Pip isn't at the van. His spot is empty (the patch behind him shows), the bench has no basket, and he is up in the home picture's maple at the fork, collecting, drawn at home's size. He can't be picked up while a session runs.

### 2.7 Picking Pip up (home only)

- **Pick up:** touch Pip and move your finger. He lifts off where you hold him: his body hangs below your finger, he swings with your finger's speed, his feet kick, his tail swishes and his shadow stays on the ground. A tap without moving still makes him hop, as today, and dragging anywhere else still pans the picture.
- **Where you can take him:** anywhere over the picture, from the sky down to the front edge of the grass. He can't be dragged below the grass.
- **Letting go in the maple** (its canopy or trunk):
  - He grabs on, with a little scrabble.
  - He climbs to the trunk and down it in bounds to the lowest bit you can see, just above the van's back door.
  - He leaps down in front of the door onto the grass.
  - Then he rushes home.
- **Letting go over the van's floor inside:** he drops onto the floor and trots to his spot.
- **Letting go anywhere else:**
  - He falls straight down to the grass under where you let go.
  - If you let go over the grass itself, he lands right there.
  - He lands with a squash, shakes himself off and rushes home.
- **Rushing home:** he runs along the grass on his little legs, with fast steps and a lean forward:
  - From the left side, along the front of the crates to the doormat.
  - From the right side, straight to the doormat.
  - Then he hops onto the bench and up to his spot, and gives a happy settle.
- **Grabbing him again** at any point starts over from your finger.
- **When he can't be picked up:** with Reduce Motion, or while a session runs.

### 2.8 His feet

His two feet are cut from the concept picture, both at home and in the maple:

- **Near foot:** the one in front, drawn over his body.
- **Far foot:** mostly hidden under his belly, drawn behind his body.

How they move:

- **Walking, running, climbing:** they step in turn. Each foot lifts and swings forward while the other is planted, and the body bobs once per step, as today.
- **Hopping:** both feet tuck up.
- **Held:** they kick in turn.
- **Standing:** they're still, exactly where the picture has them.

When a foot lifts, you see the floor where it was, as you would.

## 3. Geometry

- **One world for both scenes.** The maple scene's canvas (`VanCanvas.tree`, 1200 × 2600) is the home picture's own pixels from (0, 0) at 1:1. So one camera in home-picture pixels frames either scene, and the canopy matches pixel for pixel.
- **Camera:** a centre `(x, y)` in home-picture pixels and a zoom relative to home's fit scale.
  - **Home framing:** the home canvas centre (928, 2018), zoom 1.
  - **Maple scene framing:** (600, 1300), zoom `k = tree.scale / home.scale` (1.55 on an iPhone 17).
  - **Canopy close-up for the dissolves:** (600, 800), zoom 2.6. It frames only the maple and the van's top, so Pip is out of it, and its top is inside the picture's, so the canopy never ends in bare sky. No frame of a film shows past either picture's edge.
  - **Drawing a scene at a camera:** draw it at its own fit, scale it by `zoom / base` about the screen's middle, and shift it by `(base centre − camera centre) × home.scale × zoom`.
- **Pip at home, in home-picture pixels** (`PipHome`):
  - Stand (1185, 1650).
  - Bench (1265, 1748). The basket sits on the bench at its left end.
  - Doormat (1260, 1900).
  - Beside the big basket (185, 1790). The big basket's mouth is at (318, 1700).
  - Off the left edge (−90, 1760).
- **The way home along the front, left to right** (`HomeGround.frontPath`): (185, 1790) → (300, 1890) → (440, 1930) → (480, 2050) → (640, 2125) → (800, 2125) → (960, 2150) → (1120, 2120) → (1260, 1900).
- **The ground he falls to** (`HomeGround.landing(x)`): that path's height at x, carried on to the right through (1560, 1800) and (1780, 1780), and to the left at 1770.
- **The grass's front edge** (the lowest he can be dragged): (150, 1850), (400, 2100), (750, 2160), (950, 2180), (1150, 2145), (1350, 2040), (1500, 1970), (1820, 1800).
- **The maple at home:**
  - Canopy: x 0 to 1200, y 0 to 700.
  - Trunk: from the fork (440, 668) down its middle to (300, 1105), the lowest point you can see above the back door.
  - He leaps from there to (185, 1790).
- **The van's floor inside:** x 960 to 1330, between y 1450 and his stand's line. He lands at y 1650 and walks to the stand.
- **Pip in the maple scene** (`VanTreePip`): his feet at the fork (440, 668).
  - The ground is at y 1598.
  - The foot of the trunk is at (560, 1598).
  - He enters from (1330, 1598) and leaves the same way.
  - The three climbing bounds stop at y 1288, 978 and 668.
- **Pip in the maple at home, during a session:** the same fork, at 0.5 / 0.61 of the scene's size, so he's home's size.

## 4. How it's built

### 4.1 MapleCore: pure, and tested first

- **`PipFeet`:**
  - `stepping(phase:)` gives each foot's lift and swing for a stride phase.
  - `tucked`, `kicking(at:)` and `still` cover the other states.
  - Each foot is `(lift, swing, turn)` in Pip's own pixels.
- **`PipHomePose`:**
  - It gains `near` and `far` feet, still by default, so every existing act draws as before.
  - `Walk` steps the feet.
  - The hop tucks them.
- **`HomeGround`:**
  - `landing(x:)` and `grassFront(x:)`.
  - `clamp(_:)` keeps a held Pip on the picture.
  - `region(at:)` says what's under a point: `.maple`, `.vanFloor` or `.open`.
  - `routeHome(from:)` gives the waypoints to the doormat; from the van's floor it's straight to the stand.
- **`PipCarry`** handles the hold and the way home as pure functions of time:
  - `Held` gives the pose under the finger: the grab offset, a swing from velocity and kicking feet.
  - `Return(from: dropPoint, at: velocity)` builds the plan: fall or cling and climb, land, run, hop, hop, settle. Its `scene(at:)` and `seconds` describe it.
- **`PipStage`** gains two calls:
  - `hold(...)` starts or updates the hold.
  - `drop(...)` starts the way home and hands back to the acts once he's home.
- **`VanCamera`:** `x`, `y` and `zoom`, with `.home`, `.tree(k:)` and `.canopy`, and easing between two cameras.
- **`VanFilm`** (`.start`, `.end`, `.endEarly`):
  - `seconds`.
  - `frame(at:k:)` gives a `VanFilmFrame`:
    - the camera and the dissolve (0 is home, 1 is the maple scene);
    - Pip at home (`PipScene?`), or nil when he's away;
    - the basket on the bench (`Bool`);
    - Pip in the maple scene (`TreePip?`: his place, facing, lean, squash, feet, the leaves in his basket, and whether he's settled);
    - the leaves tipping in;
    - the counter's progress;
    - the words' opacity.
  - Every film starts and ends where the screens around it are: home's framing with Pip at his spot; the maple scene's framing with Pip settled.

### 4.2 The app

- **`VanHomeScene`:** home's picture, its moving parts and Pip, drawn at fit. It's taken out of `VanHomeView` so the films can draw it too.
- **`VanPipLayer`:**
  - Draws his feet pieces.
  - Draws the basket in his paw when he carries it, and on the bench when he doesn't.
  - Draws Pip in the maple during a session.
- **`VanTreePipFigure`:** Pip in the maple scene in his square: body, feet, basket and lids. Used by `VanTreePipCollecting` and by the films.
- **`VanFilmStage`:** draws a `VanFilmFrame`. The maple scene goes underneath at the camera, home goes over it at `1 − dissolve`, then the counter.
- **The start film:** `RunningSessionView` decides it should play and hands it to `VanTreeSessionView`. That view draws the film over its own scene and holds its words back until the film ends.
- **The end film:** `FocusView`'s receipt route shows `VanEndFilmView` where `VanTreeMomentView` was, then the receipt fades in.
- **Picking him up:** `VanHomeView`'s pan gesture checks where a drag starts. If it starts on Pip, the drag carries him; anywhere else, it pans as today.

### 4.3 The art (`Scripts/art/concept/`)

- **The feet:**
  - Each foot is a mask in the close-up (`pip-from-van.jpg`): the near foot below its ankle crease, and the far foot below his belly line.
  - Pieces are cut both for home (`VanHomePipFootNear`, `VanHomePipFootFar`, in `HOME_BOX`) and for the maple (`VanTreePipFootNear`, `VanTreePipFootFar`, in `PIP_BOX`).
  - `VanHomePip` and `VanTreePipAlone` are cut again without the feet.
  - Put back together at rest, home must still match the picture, as the script's own check already tests.
- **No other new art.** The bench basket and the carried basket are the existing `VanTreeBasket…` layers.

## 5. Testing

- **Swift Testing, written first, for every pure type:**
  - The feet are still at rest and step in turn.
  - The landing line and the grass edge hold.
  - Each drop region gives the right plan, and every plan ends at the stand.
  - The camera's ends match: home's framing, the maple's framing, and the canopy where both dissolves happen.
  - Pip is off screen whenever the dissolve is between 0 and 1.
  - Each film starts and ends on its neighbours' frames.
  - The end film's counter moves only after the tip, and never in the early end.
  - Times are clamped, and NaN is safe.
- **In the simulator:**
  - DEBUG `-MapleDemoFilm start|end|endEarly[:seconds]` and `-MapleDemoDrop x,y[:seconds]`.
  - Each film recorded as video. Frames are pulled every 50 ms and compared to prove motion (`simulator-animation-check`).
  - Screenshots of the key frames.

## 6. Not in this

- New drawings of Pip (climbing or carrying poses).
- Sound.
- Films for evening sessions.
- Picking Pip up in the maple scene during a session.
