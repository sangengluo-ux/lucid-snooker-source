#!/usr/bin/env python3
import argparse
import hashlib
import json
import re
import shutil
from pathlib import Path

EXPECTED_COMMIT = "8b0666291d563073992bad4fa454220266b0c8af"
TEMPLATE_FILES = ("project.godot", "visual_harness.tscn", "visual_harness.gd")


def git_blob_sha(data: bytes) -> str:
    header = f"blob {len(data)}\0".encode("ascii")
    return hashlib.sha1(header + data).hexdigest()


def sha256(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--workspace", required=True)
    parser.add_argument("--output", required=True)
    args = parser.parse_args()

    workspace = Path(args.workspace).resolve(strict=True)
    output = Path(args.output).resolve()
    if output.exists():
        raise SystemExit("Refusing to overwrite existing CI harness directory.")
    output.mkdir(parents=True)

    manifest_path = workspace / "automation" / "local-agent" / "VISUAL_SOURCE_ALLOWLIST.json"
    manifest_bytes = manifest_path.read_bytes()
    if git_blob_sha(manifest_bytes) != "75b5ffc6f2c3b924b9f1a532b496c9b05a2909bf":
        raise SystemExit("Pinned allowlist manifest Git blob SHA mismatch.")
    manifest = json.loads(manifest_bytes.decode("utf-8-sig"))
    if (
        manifest.get("schema") != "lucid-visual-source-allowlist-v1"
        or manifest.get("source_commit") != EXPECTED_COMMIT
        or manifest.get("repository") != "sangengluo-ux/lucid-snooker-source"
        or manifest.get("branch") != "visual/broadcast-ultra"
        or len(manifest.get("files", [])) != 56
    ):
        raise SystemExit("Pinned visual source allowlist identity/count mismatch.")

    seen = set()
    for entry in manifest["files"]:
        rel = entry["path"]
        path = Path(rel)
        if path.is_absolute() or ".." in path.parts or "\\" in rel or rel in seen:
            raise SystemExit(f"Unsafe or duplicate allowlist path: {rel}")
        seen.add(rel)
        source = workspace / path
        data = source.read_bytes()
        actual = git_blob_sha(data)
        if actual != entry["git_blob_sha"]:
            raise SystemExit(f"Git blob SHA mismatch: {rel}")
        target = output / path
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_bytes(data)

    template_root = workspace / "automation" / "local-agent" / "harness-template"
    for name in TEMPLATE_FILES:
        shutil.copyfile(template_root / name, output / name)

    shader_path = output / "audience_live.gdshader"
    shader_source = shader_path.read_text(encoding="utf-8")
    shader_patched, shader_count = re.subn(r"\bTIME\b", "0.0", shader_source)
    if shader_count < 1:
        raise SystemExit("Expected audience shader TIME token was not found.")
    shader_path.write_text(shader_patched, encoding="utf-8", newline="\n")

    arena_path = output / "arena.gd"
    arena_source = arena_path.read_text(encoding="utf-8")
    pattern = re.compile(
        r"func _process\(delta: float\) -> void\s*:\s*_clear_sightline\(\).*?(?=\r?\nfunc _perimeter\()",
        re.S,
    )
    arena_patched, arena_count = pattern.subn(
        "func _process(delta: float) -> void :\n"
        "    _clear_sightline()\n"
        "    for mat in walls:\n"
        '        mat.set_shader_parameter("blend", 1.0)\n',
        arena_source,
        count=1,
    )
    if arena_count != 1:
        raise SystemExit("Expected exactly one audited arena _process block.")
    arena_path.write_text(arena_patched, encoding="utf-8", newline="\n")

    patch_record = {
        "schema": "lucid-harness-determinism-patch-v2",
        "scope": "test-copy-only",
        "production_source_modified": False,
        "patches": [
            {
                "file": "audience_live.gdshader",
                "operation": "replace Godot TIME tokens with constant 0.0",
                "replacements": shader_count,
                "original_sha256": sha256(shader_source.encode("utf-8")),
                "patched_sha256": sha256(shader_patched.encode("utf-8")),
            },
            {
                "file": "arena.gd",
                "operation": "retain sightline update; freeze animated poster transition at blend 1.0",
                "replacements": arena_count,
                "original_sha256": sha256(arena_source.encode("utf-8")),
                "patched_sha256": sha256(arena_patched.encode("utf-8")),
            },
        ],
    }
    (output / "harness-determinism-patch.json").write_text(
        json.dumps(patch_record, indent=2) + "\n", encoding="utf-8"
    )
    print(f"GODOT_CI_HARNESS_STAGED files={len(seen)} output={output}")


if __name__ == "__main__":
    main()
