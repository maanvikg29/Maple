# No sleep in Maple; wind-down becomes an evening focus session: design

Status: **Built 29 Nov 2026** (plan `docs/superpowers/plans/2026-11-29-no-sleep.md`). The owner answered §6's three questions on 28 Nov 2026: no leaves for the evening session; a sheet before it starts; drop the old ledger branch and delete the sleep ledger.

What the owner said on 28 Nov 2026:
- "remove all the sleep stuff". Earlier the same day: "no sleep feature in the app".
- Wind-down stays, but as an **evening focus session**: the zzz button starts a session that rests your chosen apps until morning, with a sleepy Pip. The bedside clock screen goes.
- The zzz button shows **in the evening only**, so Settings keeps a bedtime.
- The scheduled morning and bedtime blocks stay as plain focus time (asked earlier).

This overrides `CLAUDE.md`'s sleep lines, spec D9, and the syrup van design's "sleep stays" lines (§1, §6 and §9). Those documents are updated in step 5.

---

## 1. What goes

**What the member sees**
- **Apple Health**, everywhere:
  - the onboarding step ("Grow leaves from your sleep");
  - Privacy's Apple Health row and its primer;
  - the "Turn on Apple Health" prompts;
  - the import that runs in the background.
- **The wind-down screen**: the dim bedside clock, Goodnight, and its fade to black. Also the bedside log behind it.
- **Sleep settings and questions**:
  - the sleep goal;
  - the wind-down reminder notification;
  - onboarding's "how much sleep do you need" and "how long to wind down" questions.
- **Home's sleep captions**: last night's sleep, "in bed", "until bed", "wake-up". Also the words "Start wind-down" and "Return to wind-down" (the zzz button replaces them), and Sleep sounds.
- **Rested nights**, anywhere they still show.
- **Copy that mentions sleep**, including the footer "Your sleep, focus and screen data never leave your iPhone." in Privacy and About.

**The system side**
- The HealthKit entitlements, in both the free and the paid tier.
- Apple Health's two usage strings, and the background-delivery setting.
- The App Store category moves from Health & Fitness to Productivity.

**Code.** About 21 files are deleted outright, with their tests:
- the importer, the permission and the sample readers;
- the demo seeders;
- the Health primer;
- `NoSleepHint`, `WindDownView`, `BedsideLog` and `WindDownSession`.

About 50 more files lose their sleep parts. The implementation plan will list every file.

## 2. What stays, and what it's called

**Settings: "Evenings"** replaces "Sleep schedule". It holds:
- bedtime;
- wake time;
- when wind-down starts (30, 45 or 60 minutes before bed), which is when the zzz button appears;
- whether weekends are different.

It keeps the same file and the same model, so nothing is lost.

**Onboarding: "Your evenings"**
- It keeps the two wake-time questions and the schedule step, reworded as when you put the phone down and when you get up.
- Saving it still ends the first run.

**Rules that hang on bedtime stay exactly as they are:**
- time after bedtime doesn't count as time saved;
- the streak's day turns at bedtime;
- the evening and night greeting.

## 3. The evening session (new)

- **Starting it.** The zzz button shows from wind-down start until morning. Tapping it opens a small sheet, "Rest your apps until 7:00 AM", with your chosen apps and a Start button, so a stray tap never starts a night-long session. **Decided** (question 2).
- **How long it runs.** Until tonight's wake time, not a length on the clock. End early works as it does for the timer.
- **The scene.** The session's maple, at night:
  - Pip asleep up in the tree, eyes closed, with a few Zs drifting up;
  - a dusk-to-night sky, with the string lights glowing;
  - calm by default: no falling leaves, and no basket filling.

  The time shows as "Until 7:00 AM", with the time left smaller beneath it.
- **Leaves: none.** **Decided** (question 1). The evening session is only for resting your apps: it earns no van leaves and no time saved. (Paying for the whole night would have flooded the van: 8.5 hours is about 459 leaves.)
- **The streak.** It neither counts toward the streak nor breaks it.
- **The morning.**
  - The session ends at wake time with the usual session-end notification.
  - Until Maple has a Screen Time monitor extension, the apps unlock the next time Maple opens. The free tier can't block yet anyway.
  - iOS ends the Lock Screen Live Activity after about 8 hours.
- **Under the hood.**
  - The start request gains an end time, which lets only evening sessions run past the 3-hour limit.
  - A session records that it was an evening one.
  - Leaf earnings and time saved skip such a session altogether.

## 4. The sleep ledger goes too

The owner dropped `maanvik/nightledger-simplify` (question 3; its one commit was c98c65e), so the ledger is no longer protected:
- `NightLedger.swift` and `SleepNightObservation` are deleted, with `recordSleep`, `recordNight`, vitality from nights, and their tests.
- The one thing the ledger did that stays is remembering past bedtimes, so that moving bedtime after 6 PM only applies from the next night. That moves into a small `ScheduleHistory` with the same rule and its existing tests.
- The two sleep reward categories stay in `rewards.json` and in `RewardCategoryID` until the species cleanup that's already planned. The catalogue needs every category it lists, and nothing can earn them any more.

**Rested-night leaves already earned**
- They are kept; counters never go down. The van never shows them.
- The stale `health.json`, `sleep-import.json` and `bedside.json` files are deleted at launch.

## 5. Order of work

Each step builds with zero warnings, passes the full test suite, and is checked in the simulator before the next one starts.

1. Remove Apple Health and the wind-down screen: entitlements, usage strings, Privacy, onboarding's Health step.
2. Settings and onboarding: the "Evenings" wording; drop the sleep goal, the sleep-need and wind-down questions, and the wind-down reminder.
3. Home: drop the sleep captions; the zzz button opens the evening session's sheet.
4. The evening session: runs until wake time, earns nothing, and has the night scene with sleeping Pip.
5. Docs: `CLAUDE.md`, `README.md`, `docs/decisions.md`, the debug arguments, entitlements, and the specs' "sleep stays" lines.

## 6. The owner's answers (28 Nov 2026)

1. **Leaves in an evening session**: none at all.
2. **Starting it**: a "Rest your apps until 7:00 AM" sheet first.
3. **The old `maanvik/nightledger-simplify` branch**: dropped; the sleep ledger is deleted too.
