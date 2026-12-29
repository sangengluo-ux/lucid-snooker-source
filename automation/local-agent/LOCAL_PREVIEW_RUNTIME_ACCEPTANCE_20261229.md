# V0.2.2 Local Preview Runtime Acceptance — 2026-12-29

## Result

**PASS — approved A-only visual preview launch on the user's Windows PC.**

The user installed the V0.2.2 preview repair and confirmed that no other game was running before starting the preview. The local console output and screenshot supplied on 2026-12-29 show:

- `GODOT_RESOURCE_IMPORT_OK` after the isolated A-stage project imported its resources, including the broadcast camera scene.
- Godot 4.7.2 launched the isolated visual harness in Forward+ mode.
- The harness created its preview capture and emitted `VISUAL_HARNESS_PREVIEW_READY`.
- The separate Godot window rendered the venue, table, and fixed ball layout rather than a black screen.
- The launcher displayed the 1920×1080 preview-running notification.

Approved baseline A: `8b0666291d563073992bad4fa454220266b0c8af`.

## Scope

This acceptance covers only the user-started A-only preview path after the import-order repair. It confirms the local resource-import gate and the harness's fail-closed initialization guard on the user's machine.

Diagnostic B remains staged-only in preview mode and was not opened. The production game, main branch, EOS, online services, updater, gameplay physics, and rules were not part of this preview.

## Still not accepted

This result does **not** constitute completion of the V0.2 local A/B runtime acceptance. The following gates remain open:

1. Run the separate, explicitly opted-in A/B capture pipeline on the user's PC.
2. Verify paired 1920×1080 captures and the 120-sample / 22-ball metadata contract for both A and B.
3. Review the pixel-audit JSON and Markdown evidence report.
4. Test game/fullscreen detection, pause/stop behavior, and repeated-capture stability.
5. Keep queue-driven unattended capture and report upload disabled until those checks pass.

The existing V0.1 monitor and startup configuration remain unchanged.
