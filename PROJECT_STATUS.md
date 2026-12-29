# Lucid Snooker — Project Status

Last updated: 2026-12-29 (UTC)

## Protected project boundaries

- Production branch: `main` (v5.3.7). Do not modify, merge into, or release from this branch without explicit approval.
- Visual development branch: `visual/broadcast-ultra`.
- Local automation branch: `automation/local-test-agent`.
- All local test copies must remain under `D:\\Godot\\test\\`.
- Do not modify EOS, online play, room codes, P2P, physics, rules, shot parameters, updater/release paths, or the formal installation.
- Do not merge PRs or publish an EXE as part of visual A/B work.

## Current verified state

| Area | Status | Evidence |
|---|---|---|
| Visual baseline | Stage 26 complete; accepted resin roughness remains 0.20 | `visual_audit/STAGE26_REPORT.md` and visual branch review commit |
| Local Test Agent | v0.1 installed on the user's Windows account | User-confirmed install output and process/log verification |
| Queue connectivity | Verified | User-confirmed HTTPS read of `automation/queue/current.json` |
| v0.1 behavior | Monitor-only; polls every 300 seconds and records manifests | `automation/local-agent/Lucid-TestAgent.ps1` |
| Local preflight | Completed; project/test roots exist, Godot executables found under `D:\\Godot\\4.7.2`, display 2048×1152, D: free 506.8 GB | User-provided output. Runtime version query did not return output; version is inferred from path/name only, not runtime-confirmed |
| v0.2 preflight probe | Published and executed; basic environment discovery succeeded | `automation/local-agent/Probe-LucidTestEnvironment.ps1`; bounded discovery only, no game launch or network access |
| Local evidence report builder | Windows PowerShell parsing, static safety checks, paired PNG/metadata/pixel report integration fixture passed in GitHub Actions | `automation/local-agent/New-LucidVisualReport.ps1`; commit `902b520e7d8650d229e1b4d595acaef1d4d573b4`; successful Windows CI run `52385166048`; not installed or invoked by v0.1 |
| Automated game launch/capture | Minimal harness template, deterministic patcher, and pinned source stager prototype added; runtime still disabled | `automation/local-agent/harness-template/`, `Set-LucidHarnessDeterminism.ps1`, `VISUAL_SOURCE_ALLOWLIST.json`, and `Stage-LucidVisualSource.ps1`; no Godot launch yet |
| Automated report upload | Not implemented | No credential-safe write-back mechanism configured |
| Local storage retention | Policy designed: temporary A/B copies, latest 3 archived runs retained locally, long-term small reports/metrics, 30 GB free-space reserve, cleanup limited to agent-owned paths | `automation/local-agent/V0.2_IMPLEMENTATION_PLAN.md`; implementation still pending |
| PC gaming protection | Updated per user preference: defer only while another game is detected; ordinary desktop use does not block tests; bounded test window, pause/resume and safe-stop required | `automation/local-agent/V0.2_IMPLEMENTATION_PLAN.md`; implementation and acceptance test pending |
| On-demand visual preview | Added to v0.2 plan: user-started isolated preview copy, separate from A/B automation and production install | `automation/local-agent/V0.2_IMPLEMENTATION_PLAN.md`; implementation and isolation checks pending |

## Current v0.2 progress checkpoint

The report-inventory prototype now has a documented run-manifest schema and a Windows CI parser/static-safety check. A disposable Windows integration fixture has also been added to validate report generation against paired sample PNGs. The integration workflow passed in GitHub Actions run 52385166048: four PowerShell scripts parsed, the report builder passed static safety checks, and a disposable A/B PNG fixture generated a valid one-pair report. This is CI evidence only, not runtime acceptance on the user's PC.

The prototype is not deployed to the user's PC and does not change the installed v0.1 monitor. A static visual dependency audit now identifies `base_view.gd` as a plausible test-only rendering entry point and lists its first-pass scripts/assets. The isolated project template, immutable A/B source stager, test-copy animation pinning, gated Godot capture runner, 120-frame performance sampling, per-ball ROI pixel audit, and combined report generation now exist as branch prototypes. Official Godot 4.7.2 headless import and GDScript parsing passed CI. The full A/B source-staging integration test is being exercised in Windows CI; local graphical capture, preview shortcut, queue integration, secure report upload, and deployment remain unimplemented.
 
## Current task

Design and implement v0.2 in gated stages. The first-stage preflight script has been run successfully. A later version-query attempt produced no visible output, so runtime version confirmation is non-blocking and deferred. The preflight script is being adjusted to avoid launching Godot even for a version probe. It does not launch the game, modify project files, access credentials, or upload anything. Full visual capture remains disabled until a deterministic capture harness and safety checks are reviewed.

## Next milestones

1. **v0.2-preflight:** script published and successfully executed. Godot binary locations were found. The path indicates 4.7.2, but the runtime version has not been confirmed. Future preflight probes will not launch the Godot executable.
2. **On-demand visual preview:** provide a user-started isolated latest-visual-build launcher, subject to EOS/updater isolation checks.
3. **v0.2-source staging:** fetch only explicitly approved immutable visual-branch commits; verify commit IDs and allowed file changes; stage A/B copies only below `D:\\Godot\\test\\`.
4. **v0.2 deterministic capture:** add a dedicated, opt-in visual test harness with fixed scene, camera, resolution, and capture points. Must not depend on arbitrary queue commands or interact with EOS/networking.
5. **v0.2 report packaging:** generate screenshots, pixel metrics, logs, and a Markdown report locally.
6. **v0.2 report publishing:** only after a narrowly scoped, secure GitHub credential mechanism is selected and tested. Never put tokens in the queue, repository, script, or plaintext config.

## Current operator action

No further local command is required now. Continue static design of the test-only rendering harness; a runtime version query can be revisited later without blocking source-staging design. The user does not need to keep ChatGPT or Doubao open for v0.1 monitoring. Windows must remain powered on and the user session signed in for the monitor to poll.


## Startup isolation security gate — 2026-12-29

Static review added `automation/local-agent/STARTUP_ISOLATION_SECURITY_REVIEW.md`. The normal project startup is not an acceptable automated-test entry point: `project.godot` declares EOS-related autoloads and `UpdateService`, and contains an EOS client-secret setting. No secret value is copied into the review. Do not launch the normal project for automated capture or preview, even from a copied folder.

The next task is a clean, minimal test-harness dependency audit. The harness must not include the production project configuration, EOS addon/configuration, online manager, or updater. No runtime capture or preview is enabled until this isolation is demonstrated. The owner should rotate the EOS client secret because it is present in repository history.


## Visual harness dependency audit — 2026-12-29

Added `automation/local-agent/VISUAL_HARNESS_DEPENDENCY_AUDIT.md`. Static inspection identifies `base_view.gd` as a plausible isolated visual entry point: it builds the venue/table/light environment and exposes `show_balls()` for deterministic ball placement. The initial allowlist includes its direct scripts/shaders plus the Ultra table binary, arena models, venue/audience images, and cloth textures.

This is not yet a complete transitive closure or runtime approval. Dynamic resource paths, all import sidecars, table binary path behavior, and a dedicated camera/test scene still need review. No harness was created or launched in this step.


## Harness template checkpoint — 2026-12-29

Added a minimal project template under `automation/local-agent/harness-template/` with its own project settings, scene, and fixed camera/ball-layout capture script. It has no production autoloads and does not load the practice scene. Captures are written to the harness-specific Godot user-data directory and metadata records the actual output directory and viewport dimensions.

Added `Set-LucidHarnessDeterminism.ps1`, which is restricted to agent-owned run folders. It records SHA-256 hashes and applies test-copy-only changes to freeze audience shader time and arena poster transitions while retaining sightline updates. The Windows static-check workflow now parses this script and includes a disposable fixture test. The workflow result has not yet been confirmed; no runtime test has been run.

The template still requires the full immutable source staging module and a complete allowlist. Do not install or run it on the user's PC yet.


## Pinned source staging checkpoint — 2026-12-29

Added `VISUAL_SOURCE_ALLOWLIST.json` with 56 exact paths and Git blob SHA-1 values pinned to visual commit `8b0666291d563073992bad4fa454220266b0c8af`. Added `Stage-LucidVisualSource.ps1`, which downloads only those paths from the fixed raw GitHub host and verifies Git blob hashes before accepting them. It rejects path traversal, reparse points, and overwrites, and writes only under the agent-owned run root. The normal project configuration and protected startup files are excluded.

This is a single pinned-baseline staging prototype, not the A/B source copier. It has not been run locally or deployed. The updated Windows static-check workflow is intended to parse and inspect the stager; its run result is not yet confirmed.


## A/B capture and pixel audit prototype — 2026-12-29

Added `Stage-LucidVisualAB.ps1` and `Invoke-LucidVisualAB.ps1`. The A/B stager validates immutable commits against the current visual branch, rejects non-allowlisted diffs, stages only 56 verified visual resources, copies the isolated harness template, and applies the same test-only deterministic patch to each side.

The gated local runner requires an explicit `-ConfirmNonGamingSession`, checks known Steam/Epic/Xbox/GOG/Ubisoft/EA game install paths and fullscreen foreground windows, uses only the fixed Godot 4.7.2 GUI executable, performs a headless import/parse pass, then captures A and B in a windowed session. It writes screenshots directly into each agent-owned `captures` folder and tracks the exact Godot PID/start time; if a game appears it stops only that exact process and defers. The game-detection logic is a first-pass heuristic and still requires local acceptance against representative games and ordinary full-screen video.

The harness now records 120 frame-time samples and screen-space ROIs for all 22 balls. `New-LucidVisualPixelAudit.ps1` plus `LucidPixelAudit.cs` compares paired screenshots and reports global pixel difference, clipping/brightness/saturation, white-ball highlight clipping, and red-ball clipping. `New-LucidVisualReport.ps1` combines pixel metrics and A/B performance summaries.

Windows CI run 52485618939 completed successfully for the PowerShell parsers, static safety checks, allowlist dependency closure, isolated project configuration, and pixel-audit C# fixture. This is CI/static evidence only. The actual Godot 4.7.2 project import, GDScript parser, visual capture, frame-time measurements, and local game-detection behavior have not yet been validated on the user's PC. Do not install or run unattended yet.


## Godot 4.7.2 parser/import CI — 2026-12-29

GitHub Actions downloaded the official Godot 4.7.2 Linux editor archive, verified its SHA-256, staged the exact 56-file allowlist plus the isolated harness template, and ran Godot headless `--import`. The import completed successfully, including the audience/venue/table textures and broadcast camera GLB. The harness GDScript and its preloaded visual scripts parsed without errors in CI. This confirms project/resource import and script parsing, not graphical runtime rendering or visual correctness on the user's Windows GPU.

The Windows CI pipeline also passed PowerShell parser/static-safety checks and the report builder fixture containing paired PNGs, 120-sample capture metadata, and pixel-audit metrics. An end-to-end Windows source-staging fixture is now being tested separately.
