#!/usr/bin/env python3
"""Contexte de release : sources de version, workflows GitHub Actions, dernier tag."""

import json
import os
import pathlib
import re
import subprocess

SKIP_DIRS = {
    ".git",
    ".hg",
    ".svn",
    "node_modules",
    "vendor",
    "dist",
    "build",
    "out",
    ".output",
    ".next",
    ".nuxt",
    ".svelte-kit",
    "tmp",
    "target",
    "bin",
    "obj",
}


def git(*args):
    try:
        return subprocess.run(
            ["git", *args], capture_output=True, text=True, check=True
        ).stdout.strip()
    except Exception:
        return ""


top = git("rev-parse", "--show-toplevel")
root = pathlib.Path(top or ".").resolve()
out = []


def rel(p):
    return str(p.relative_to(root))


# --- version sources ----------------------------------------------------
def json_version(p):
    try:
        v = json.loads(p.read_text()).get("version")
        return v if isinstance(v, str) else None
    except Exception:
        return None


def regex_version(rel_path, pattern):
    p = root / rel_path
    if not p.is_file():
        return None
    m = re.search(pattern, p.read_text(), re.M)
    return m.group(1) if m else None


def cargo_source_versions(root):
    """Versions d'un dépôt Cargo, workspace compris.

    Clés `Cargo.toml:<ligne> [section]`. Un membre qui hérite
    (`version.workspace = true`) ne compte pas : la source est
    `[workspace.package]`. Un membre avec une version littérale est une
    source à part entière.
    """
    p = root / "Cargo.toml"
    if not p.is_file():
        return []
    text = p.read_text()
    lines = text.splitlines()
    found = []

    def section_version(header):
        start = next((i for i, l in enumerate(lines) if l.strip() == header), None)
        if start is None:
            return None
        for i in range(start + 1, len(lines)):
            line = lines[i]
            if line.startswith("["):
                return None
            m = re.match(r'^version\s*=\s*"([^"]+)"', line)
            if m:
                return m.group(1), i + 1
            if re.match(r"^version\.workspace\s*=", line):
                return None
        return None

    def add(prefix, header):
        hit = section_version(header)
        if hit:
            version, line = hit
            found.append((f"{prefix}:{line} {header}", version))
            return True
        return False

    own = add(rel(p), "[package]")
    ws = add(rel(p), "[workspace.package]")

    members = re.search(r"^members\s*=\s*\[(.*?)\]", text, re.M | re.S)
    inherits = False
    if members:
        for pattern in re.findall(r'"([^"]+)"', members.group(1)):
            for member in root.glob(f"{pattern.strip('/')}/Cargo.toml"):
                if member.resolve() == p.resolve():
                    continue
                member_text = member.read_text()
                m = re.search(r"^\[package\](.*?)(?=^\[|\Z)", member_text, re.M | re.S)
                if not m:
                    continue
                if re.search(r"^version\.workspace\s*=", m.group(1), re.M):
                    inherits = True
                    continue
                line = re.search(r'^version\s*=\s*"([^"]+)"', m.group(1), re.M)
                if line:
                    header_line = (
                        member_text[: m.start(1)].count("\n")
                        + 2
                        + m.group(1)[: line.start()].count("\n")
                    )
                    found.append(
                        (f"{rel(member)}:{header_line} [package]", line.group(1))
                    )

    return found, inherits and not ws


def csproj_version():
    for p in sorted(root.glob("*.csproj")):
        m = re.search(r"<Version>([^<]+)</Version>", p.read_text())
        if m:
            return f"{p.name}: {m.group(1)}"
    return None


os.chdir(root)
warnings = []
sources = {}  # "path[:line]" -> version


def add(path, version):
    if version:
        sources[str(path)] = version


# package.json (racine + monorepo, profondeur 2)
for dirpath, dirnames, filenames in os.walk(root):
    depth = len(pathlib.Path(dirpath).relative_to(root).parts)
    dirnames[:] = sorted(
        d for d in dirnames if d not in SKIP_DIRS and not d.startswith(".")
    )
    if depth >= 2:
        dirnames[:] = []
    if "package.json" in filenames:
        p = pathlib.Path(dirpath) / "package.json"
        add(rel(p), json_version(p))

# Go : const Version = "x.y.z" (souvent cmd/<app>/main.go)
for dirpath, dirnames, filenames in os.walk(root):
    dirnames[:] = sorted(d for d in dirnames if d not in SKIP_DIRS)
    for name in filenames:
        if not name.endswith(".go"):
            continue
        p = pathlib.Path(dirpath) / name
        try:
            lines = p.read_text(errors="ignore").splitlines()
        except OSError:
            continue
        for i, line in enumerate(lines, 1):
            m = re.match(r'\s*(?:const\s+)?Version\s*=\s*"([^"]+)"', line)
            if m:
                sources[f"{rel(p)}:{i}"] = m.group(1)

if (root / "app.json").is_file():
    add(
        "app.json",
        json.loads((root / "app.json").read_text()).get("expo", {}).get("version"),
    )
for tauri in ("tauri.conf.json", "src-tauri/tauri.conf.json"):
    add(tauri, json_version(root / tauri))
cargo_sources, cargo_ws_missing = cargo_source_versions(root)
for path, version in cargo_sources:
    add(path, version)
if cargo_ws_missing:
    warnings.append(
        "Cargo.toml: des membres utilisent version.workspace mais "
        "[workspace.package] version est absent"
    )
add("pyproject.toml", regex_version("pyproject.toml", r'^version\s*=\s*["\']([^"\']+)'))
add("pubspec.yaml", regex_version("pubspec.yaml", r"^version:\s*([^\s#]+)"))
add(
    "VERSION",
    ((root / "VERSION").read_text().strip().splitlines() or [None])[0]
    if (root / "VERSION").is_file()
    else None,
)
if csproj_version():
    name, _, ver = csproj_version().partition(": ")
    sources[name] = ver

out.append(f"repo: {root}")
out.append(f"branch: {git('rev-parse', '--abbrev-ref', 'HEAD') or '?'}")
out.append(f"last_tag: {git('describe', '--tags', '--abbrev=0') or 'none'}")
out.append("")
out.append("version_sources:")
if not sources:
    out.append(
        "  (aucune version dans un fichier — la version est probablement le tag)"
    )
for path, v in sources.items():
    out.append(f"  {path}: {v}")


# --- workflows ----------------------------------------------------------
def on_block(text):
    lines = text.splitlines()
    start = next((i for i, l in enumerate(lines) if re.match(r"^on\s*:", l)), None)
    if start is None:
        return ""
    block = [lines[start].split(":", 1)[1]]
    for line in lines[start + 1 :]:
        if line.strip() and not line[0].isspace():
            break
        block.append(line)
    return "\n".join(block)


RELEASE_HINT = re.compile(
    r"release|publish|deploy|action-gh-release|goreleaser|softprops|gh release", re.I
)
GET_VERSION = re.compile(r"uses:\s*(\S*get-version[^\s]*)")
workflows, tag_push = [], False
tag_prefix = "v"

for p in sorted((root / ".github" / "workflows").glob("*.y*ml")):
    text = p.read_text()
    block = on_block(text)
    push = "push" in block
    tags = bool(re.search(r"\btags\s*:", block))
    branches = bool(re.search(r"\bbranches\s*:", block))
    if tags and push:
        trigger, releases_on_tag = "push:tags", True
    elif branches and push:
        trigger, releases_on_tag = "push:branches", False
    elif push:
        trigger, releases_on_tag = "push:toutes branches+tags", False
    else:
        trigger, releases_on_tag = "autre", False

    m = re.search(r"^name\s*:\s*(.+)$", text, re.M)
    name = m.group(1).strip() if m else p.stem
    relevant = bool(RELEASE_HINT.search(p.name) or RELEASE_HINT.search(name))

    # Source de version : tag (ref_name) ou workflow réutilisable get-version.
    vsrc = None
    if re.search(r"github\.ref_name", text):
        vsrc = "tag (github.ref_name)"
    gv = GET_VERSION.search(text)
    if gv:
        typ = re.search(r"^\s*type:\s*(\S+)", text, re.M)
        file = re.search(r"^\s*file:\s*(\S+)", text, re.M)
        pref = re.search(r"^\s*prefix:\s*(\S+)", text, re.M)
        typ = typ.group(1) if typ else "node"
        if typ == "node":
            vsrc = f"package.json ({file.group(1) if file else 'racine'}, get-version:node)"
        elif typ == "file":
            vsrc = f"{file.group(1) if file else 'VERSION'} (get-version:file)"
        elif typ == "regex":
            vsrc = f"{file.group(1) if file else 'VERSION'} (get-version:regex)"
        if pref:
            tag_prefix = pref.group(1)

    if releases_on_tag and relevant:
        tag_push = True
    workflows.append((p.name, name, trigger, releases_on_tag, relevant, vsrc))

out.append("")
out.append("release_workflows:")
if not workflows:
    out.append("  (aucun workflow GitHub Actions)")
for f, name, trigger, on_tag, relevant, vsrc in workflows:
    flags = "release" if relevant else "-"
    out.append(
        f"  {f}  name={name!r}  trigger={trigger}  "
        f"tag_trigger={'yes' if on_tag else 'no'}  [{flags}]"
    )
    if vsrc:
        out.append(f"    version_source: {vsrc}")
        if "get-version:node" in vsrc:
            fpath = vsrc.split("(")[1].split(",")[0]
            if fpath == "racine":
                fpath = "package.json"
            if not (root / fpath.lstrip("./")).is_file():
                warnings.append(f"{f}: lit {fpath} qui n'existe pas")

out.append("")
out.append(
    "release_version_source: "
    + next((v for *_, v in workflows if relevant and v), "inconnu — lire le workflow")
)
if warnings:
    out.append("warnings:")
    for w in warnings:
        out.append(f"  - {w}")

out.append("")
out.append(f"tag_prefix: {tag_prefix}")
out.append(
    f"TAG_PUSH={'yes' if tag_push else 'no'}"
    + ("" if tag_push else "   # pas de release sur tag : ne pas créer de tag")
)
print("\n".join(out))
