# Decendant handover

Read this first, before any monthly update check or any work on this repository. It records how
Decendant differs from official Decenza, what Mark decided, and how updates are brought in.

## Where we are

- Official Decenza is merged up to: **v2.2.3** (`7e0933284`). Use that commit as the merge base for
  the next update. This repository does not share git history with the official one, so
  `git merge-base` finds nothing; pass the base explicitly:
  `git merge-tree --write-tree --merge-base=<last official commit> main <new official tag>`.
- Before that, Decendant was built on `99d06f9d6` (between 2.2.1 and 2.2.2).

- The GitHub project was renamed from `Decenza-Lab` to `Decendant` on 31 Dec 2026. GitHub forwards the
  old name; never create a new project called Decenza-Lab, or old links and app updates break. Copies of
  the app up to build 3719 still look for updates at the old name.

## Who and how

- Mark is not a coder. British English, plain words, short answers. Answer questions first.
- Build only when he says "build". Bug reports and ideas go on the list, not straight into code.
- He dislikes failed builds and being the tester of unchecked work: run the checks, the Linux test
  run and look at its pictures before any Android or Windows build.
- Official updates get a build of their own, never mixed with his own changes.
- Target official releases, not the daily commits. He gets a report once a month, on the 1st.
- Layout: rows of buttons stay on one line. He hates wrapping; shorten or combine instead.
- Tell him to back up his shot history before an update that changes the database.

## What is his own (keep it when merging)

| Area | Where | What it does |
|---|---|---|
| Home screen | `layout/LabHome.qml`, `LabPrefs.qml` | Next Shot plan, chip rows (double tap selects and browses), last shot graph, notes, AI advice |
| Padlock | `LabHome.qml`, `EspressoPage.qml` | Keeps one chosen shot in grey behind the home and live graphs |
| Live shot | `EspressoPage.qml` | Drawn inside the home layout; tap for full screen |
| Shot Review | `PostShotReviewPage.qml` | One Shot Details card, closed Compare line, closed Steps line, slim bottom bar, "Use as reference" at the top |
| Compare | `ShotCompareCard.qml`, `ShotNumbersGrid.qml` | Against the reference shot for the profile, else the previous shot |
| Reference shot | `src/core/referenceshot.h`, `LabPrefs` | One per profile; drives the diagnosis, the grind advice and the AI |
| Next Grind | `GeniusGrindDialog.qml`, `grindSuggestionFor` | This bean on this profile first; a shot on another profile counts only when there is none, and is called a rough estimate. Suggested grind, what-if for another bean or profile, plus and minus |
| Equipment category | `SettingsCalibrationTab.qml` | Tab id is still `calibration`. Machine on the left, his kit on the right; grind anchors are chosen here, not on Shot Review |
| Diagnosis | `src/ai/shotanalysis.*` | One verdict shared by Shot Summary, Next Grind and the AI; judges on targets and curves, never asks about taste |
| Graphs | `ShotGraphView.qml`, `HistoryShotGraph.qml` | Thinner lines, no axis titles, tighter margins, 10 bar axis on review |
| Data box | `GraphReadout.qml` | One see-through box fixed at the top left of the plot, plus the time at the crosshair; the same on Shot Review and Compare. He does not want it moving from side to side |
| Notes box | `ExpandableTextArea.qml` | Opens to read, tap to type; stays above the Android keyboard |
| Grind on Compare | `GraphReadout.qml` | First row of the box; amber when the shots differ |
| Step popups | `StepEndTip.qml`, `ProfileStepText.js` | Hover, tap or press and hold a step's name on Shot Review: why it ended |
| Final time | `GraphEndTime.qml` | Bold end time with its own tick on Shot Review, home and Compare; ordinary numbers make way |
| Steam after milk shots | `LabHome.qml` (`openSteamNext`) | A shot from a milk recipe opens the Steam presets, now or when he is back from Shot Review, but only at Ready (`canWeighMilk`): the milk offer is refused while the shot is Ending. Never starts steam. The Linux run weighs a simulated jug after a shot (`29-jug-weighed.png`) |
| Shot Review header | `PostShotReviewPage.qml`, `QualityBadges.qml` | Always one line: badges combine ("2 issues"), then labels shorten, then the "Based on" note is cut. No jug button, no barista |
| Home controls | `LabAppControls.qml` | Dot, power, settings at the bottom left, floppy disk at the end of that line; not in the top bar |
| Copy button | `localclipboard.cpp` | Plain Windows clipboard, "Copied" only when it worked. The Windows build presses it and checks ("COPY OK") |
| Row icons | `ShotHistoryPage.qml`, `AutoFavoritesPage.qml` | Chef's hat for a recipe shot, compass for the rest |
| Phone page | `phone_page.h`, `phonescreen.cpp`, `handlePhone` in `shotserver.cpp` | Replaces the Pocket app: `/phone` shows on/off, temperature, water and a connection light, plus the tablet's own screen to tap. QR code under Settings > Connections > Network. It uses the tablet's own certificate, so a browser warns and Chrome will not install it. From 3717 the same page is on the Remote Web Access (Tailscale) link, `/web/<token>?to=phone`, where phones install it as an app; the QR code shows that link when it is active, and the home address stays as the backup. Plain http was not chosen because that weakens the original security. The Linux run drives it in Chrome (`tools/lab/phone_page_check.py`, `phone_install_check.py`, pictures `4*-phone-*`) |
| Phone widget | `widget/` (its own small Android app), `decendant-widget.yml` | The mug on the phone's Home screen: green line on, red X off, faded grey when unknown; one tap switches the machine. Set up by scanning the Phone Page code. Uses `/api/power/*` over the Tailscale link. Android allows a check only every 15 minutes, plus after a tap and while heating. The workflow tests it on an emulator (pictures on branch `widgetshots`); with `-f publish=true` it signs it and puts it on branch `downloads`. Never put it on the release page: the app's updater installs the first .apk there, so exactly one may be on it (`Decendant_<version>.apk` from 3719; the build deletes the old `Decenza_` name). Raise `versionCode` in `widget/build.gradle` for each new one |
| Presets row | `LabHome.qml` | Centred under the button it belongs to |
| AI flavour advice | `shotsummarizer.cpp`, `profile_knowledge.json` (`summary`) | Two routes, subtle and really different; the AI sees what each profile tastes like |
| Name and identity | installer, Android manifest, icons | "Decendant", publisher SnapTo, own install identity, own logo. Official strings are renamed in one place, `TranslationCatalog::resolve`; folders keep the old name on purpose |

Removed on purpose, do not bring back: Shot Map, the Pocket app's relay through Decenza's server, crash reports to
Decenza, translation downloads (languages ship inside the app), `RecipeField.qml`,
`BottomBarSubtitle.qml`, `ShotResultsCard.qml`, the barista field (names on old shots stay stored,
hidden, and new shots get none), and the milk weigh button on Shot Review.

## Decisions on official changes

| Official change | Decision |
|---|---|
| #2487 steps in words, step endings | Taken. On Shot Review it is a closed line. The old P/F/W/T letters are gone from Shot Review and the home graph; the live graph still shows them until Step Endings is switched on |
| #2424 new puck prep options | Taken. Shown in Equipment and on the Shot Review equipment line |
| #2490 earlier shot behind the live graph (after 2.2.3) | Overlaps the padlock. Keep the padlock and its grey look. Possibly borrow: show the reference or best shot when nothing is locked, and show it whole from the start. Not decided |
| #2491 countdown to Ready while warming up (after 2.2.3) | Not looked at yet |

## Waiting

1. Warm-up experiment (20 to 31 Dec 2026, his backup of 31 Dec): RESULT. 10 morning pairs with the same bean, grind,
   dose and profile, equal tamp, 2 to 3.5 min apart (27 and 30 Dec left out: grind changed). Resistance (pressure /
   flow, 5 to 35 g in the cup) was lower in the second shot in 8 of 10, mean -17% (95% range -6 to -26), about 5 s
   faster to 41 g (that figure alone is not certain). 7 back-to-back pairs later in the day: no consistent direction
   (mean 0%, single pairs -20 to +24%). Water starts cooler in the first shot (mean 2.6 C at 5 s), but how cool did
   not predict the size of the drop. So: a real tendency, too variable to correct for. AGREED by Mark
   RELEASED in 3721 (`grindHold` "firstShot"): after the first shot of the day, when it came out only a little too fine
   (`grindCall` "tooFine", `grindCallSteps` 1, not a rescue, choke or cut-short shot), the verdict says it is a
   little slow, which is common for the first shot of the day, and to keep the grind; NEXT GRIND does not move. His
   condition: only when the next shot follows quite soon, so NEXT GRIND holds for about 30 minutes after that shot
   and then gives its normal suggestion. Much too fine, or too coarse, keeps the normal advice at once. Nothing shows
   before a shot. Places: verdict in `ShotAnalysis::analyzeShot`, NEXT GRIND in `grindSuggestionFor` (`judge`),
   and the AI's `shot.grindDiagnosis`, so all three agree.
2. After an in-app update the tablet stays on its home screen instead of reopening Decendant (30 and
   31 Dec 2026). The code is intact; it needs Android's "Display over other apps" for Decendant, and he has
   not yet said whether that is on. The app asks for it once only and shows its state nowhere: a permanent
   line in Settings > About was offered. If the permission is on and it still fails, look at
   `UpdateRelaunchReceiver.java`.
   31 Dec 2026: Mark found "Appear on top" was OFF for Decendant and has switched it on. DONE: it reopened by itself after updating to 3720. Settings > About shows the state.
3. Recipe page: DONE in 3720, confirmed by Mark. A recipe that gains milk or hot water starts with the steam preset and cup used last
   (`lastUsedPreset()` in RecipeWizardPage.qml; Heater off is skipped, then the newest recipe naming one, then the
   first preset). A cup is no longer required to save: `RecipeEditFields::waterError`, `recipeWaterError` in
   recipestorage.cpp and `RecipeWaterController::recipeSetup` accept water without one and leave the live setting.
4. "Support This Project" (donation codes) removed from Settings > About on 31 Dec 2026, Mark's decision. In code,
   RELEASED in 3721. The credits to Michael Holm and Jeff Heller stay.
5. Phone page, Remote control: picture size and tap position fixed in 3720 (CI now runs it at pixel ratio 1.5).
   Not built, offered only: turn the picture sideways when the phone is held upright.
6. Release notes: Decendant is its own app now, so no "experimental redesign of Decenza" line in them.
7. Grind chart (UGS) positions, 1 Jan 2027: Mark wants them checked against more people and extended to more profiles.
   Two sources TESTED, neither sets positions between -0.5 and 2, so do not change the chart from them. (a) His own
   history: repeat Cremina shots at one setting differ by 12% in time, about 3 dial units. (b) Decent's 2,230 reference
   shots, allowed for programs via `/api/commons?kind=shot` and `/shot/<serial>/<time>` (120 requests a minute; the
   filtered `/commons/shots/?` pages are off limits): most owners never update the recorded setting. Both confirm the
   coarse end. REJECTED by Mark, 1 Jan 2027: the typical
   figures from (b) must NOT go into the verdict, NEXT GRIND or the AI. They show what owners repeat, not what is good:
   Cremina came out at 32 s, which he knows makes a horrible cup, and Decent's own guide says about 50 s at 1:2. The
   table is kept only as a record in `claude/Reference shot targets.md`.
8. Moving to a new tablet (1 Jan 2027, he is getting one): a backup does NOT carry Decendant's own `lab/*` settings
   (LabPrefs: reference shots, NEXT GRIND choices, home screen choices). They are missing from both the backup's
   extra settings and the Wi-Fi transfer. RELEASED in 3721: `src/core/labsettingsbackup.h` carries the whole `lab` group both
   ways. Shot numbers survive a restore with "Merge with existing data" off; with it on, choices already made on the
   new tablet stay.
9. Dial-in boxes on the home screen. AGREED by Mark 1 Jan 2027 RELEASED in 3721. Drawing:
   https://claude.ai/artifact/LkpqAwAvWSAGfooWmDDpd9 (four screens). In `LabHome.qml`, in the empty space of the left
   panel under the verdict and above the power button; nothing else moves or shrinks.
   - Three boxes: the last shots of this bean AND profile (grind number, "too slow" / "too fast" / "a bit slow" /
     "match"), the last box is the next grind. Two matching shots in a row: green, "Dialled in after N shots".
   - Small difference from the reference: "Normal variation. Pull it again at 19", no grind change. Repeat shots at one
     setting differ by about 12% in time in his own data, so that is the starting size of "small".
   - "Did you grind at 19?" Yes / No, in the same place, right after a shot and only when a change had been suggested.
     No lets him enter the real number, which corrects the shot.
   - NEXT GRIND line says why: "one finer", "stay here", "dialled in".
   - Long notes or an AI answer fill the panel: hide the boxes, the text has priority.
   - Must agree with the verdict, NEXT GRIND, the AI and the first-shot-of-the-day rule (item 1).
   Also AGREED by Mark 1 Jan 2027, same build, all worked out on the tablet without AI:
   - How far to move: learn what one step does on this grinder from his own close-together shots (same bean, profile and
     kit, within a few days). His history gives only -2..-9% time per unit, so start with small steps, widen only when
     the shots agree, and show "about" until then.
   - New bag: a starting grind from his own earlier bags (same profile, like roast level), marked "estimate".
   - Ageing beans: a note when shots of one bag at one setting get steadily faster over several days. A trend only,
     never from one or two shots.
   How it is built: `DialInPanel.qml` draws it; `grindSuggestionFor` (`addTrail`, `learnDialResponse`, `earlierBagsStart`,
   `addAgeing` in dialing_blocks.cpp) supplies it; the verdict's own reasons are `grindHold` and `dialledIn` in
   ShotAnalysis. "Dialled in" needs a reference shot for the profile; without one the boxes say "on target".
   Checked against his backup of 31 Dec: 79 pairs of his shots agree that 0.5 on his dial changes the time by about 3%.
10. Steam option, asked for 1 Jan 2027, RELEASED in 3721: Steam settings, lower down, "Open Steam after every shot"
   (`LabPrefs.steamAfterPlainShots`, off to begin with). A shot without a recipe then opens the steam row as a milk recipe
   does, with the preset steamed with last if Heater off was selected. A recipe without milk leaves it closed.
11. Dial-in boxes hidden most of the time, reported by Mark 2 Jan 2027 on 3721. RELEASED in 3722 (`dialTrailForShot`, `requestGrindTrail`).
   Cause: `LabHome.dialPanelMatches` shows them only when the shot on screen is the newest one AND has the bean and
   profile now loaded, so choosing another recipe hides them. Data is there: in his 31 Dec backup Yunnan, Peru 16 and
   Planadas on Cremina 42g have 11, 24 and 7 shots. Second cause: a long text in the panel hides them too.
   Fix, Mark's own design (2 Jan, replaces "follow what is loaded"): the boxes ALWAYS belong to the shot on the graph, as
   the text above them does, never to what is merely selected at the top. Double tap on a recipe, profile or bean opens
   its shots ("1 of 12"), and the boxes change with each graph. NEXT GRIND at the top keeps following what is loaded.
   AGREED 2 Jan ("number 2"): the boxes never give advice. They show only shots really pulled: the last three of that bag
   and profile up to and including the shot on the graph, which is the last box, outlined. NEXT GRIND at the top is the
   only advice. Keep the boxes over a long text, which scrolls.
   Test with the loaded bean/profile different from the graph's shot, and by stepping through a browsed list on real
   boxes (the 3721 pictures used made-up box content).
12. Zero the scale when steaming ends, asked for 2 Jan 2027, RELEASED in 3722. He pours an
   exact weight of milk into the cup already standing on the scale.
   - On `MachineState::steamFlowStopped` (steam really off; the phase stays Steaming through the purge, so phase change
     is too late and could land mid-pour), once, and only if something stands on the scale. A cup put on later is NOT
     zeroed: it could be the dose cup.
   - Big numbers only once the weight rises (about 3 g of milk), not for the tare itself: `LabHome.scaleBig` now shows
     after any tare at idle, so this one must be told apart. Gone as now: 6 s after settling, or a touch.
   - Cup lifted without a pour: the scale would read minus the cup. Zero it again when it settles there.
   - Checked in code: a shot tares itself at its start (`onEspressoCycleStarted`), hot water too; dose and jug weighing
     learn a new empty reading within 1 s. Milk must never count as a dose (5-45 g): hold bean capture until the cup is
     lifted. A tare resets both detectors (`onTareCompleted`), and the jug is at the wand then, so nothing is lost.
   - Switch in Steam settings, "Zero the scale after steaming", on to begin with (`lab/zeroScaleAfterSteam`).
   - In `PreparationController` (`onSteamFlowStopped`, `milkPourReady`); the big numbers are in `LabHome.qml` (`milkPour`).

## How to merge an update

1. Work on a branch in a separate worktree. The official team rewrites comments in bulk, so a plain
   merge reports many false clashes; align comment-only changes first, then merge. Settings pages
   merge best card by card, because his are in a different order.
2. Prove nothing of his was lost: every line he added since the old base should still be there or be
   accounted for.
3. Look for new connections to Decenza servers, database changes, and components whose meaning
   changed without a clash.
4. Run every command in `.github/workflows/text-invariants.yml`,
   `python3 tools/webclient/check_qml_inventory.py` and `python3 scripts/settings_search_index.py`.
5. Linux tests and pictures: `gh workflow run release.yml --ref <branch> -f platforms=linux -f upload_to_release=false`.
   Pictures land on the `labshots` branch.
6. Release, when he says build: a new version number needs its GitHub release page to exist first
   (tag = the version in `CMakeLists.txt`, no leading v), or the build stops at once. Raise `versioncode.txt` by one, then
   `-f platforms=android,windows -f upload_to_release=true`. Check that both files are really there
   and that the release notes show the new build number.
7. Store package: the Windows build leaves a "Decendant-Microsoft-Store-package" artifact. Its version is
   `2.2.<build>.0`, so every build is newer than the last. Send it to him zipped.
8. Update this file: the merge base, the decisions, the waiting list.
