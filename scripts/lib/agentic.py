#!/usr/bin/env python3
"""Moteur commun d'AgenticDevToolbox (Linux / macOS / WSL / CI).

Sous-commandes :
  apply     rend le registre MCP + la config OpenCode, met à jour Copilot et Claude Code
  lint      valide les skills (frontmatter Agent Skills) et les registres MCP
  package   zippe chaque skill pour un téléversement sur claude.ai

Le contexte vient des variables d'environnement posées par install.sh :
AGENTIC_HOME, AGENTIC_TOOLBOX, AGENTIC_PROFILE, OBSIDIAN_VAULT, MEMPALACE_PALACE_PATH,
MEMPALACE_CMD, AGENTIC_LAYERS (dossiers de couches séparés par os.pathsep, du socle à
l'overlay). Windows a son équivalent natif dans install.ps1 (pas de dépendance Python).

Jetons dans le registre :
  {{NOM}}  résolu à l'installation (chemins, commande MemPalace…) ; vide si inconnu
  ${NOM}   laissé tel quel : variable d'environnement lue par le harnais au lancement
           (secrets). Converti en {env:NOM} pour OpenCode.
"""
import argparse
import json
import os
import re
import shlex
import shutil
import subprocess
import sys
import zipfile
from pathlib import Path

SKILL_NAME_RE = re.compile(r"^[a-z0-9]+(-[a-z0-9]+)*$")
SERVER_KEYS = {"description", "command", "url", "env", "headers", "requires",
               "profiles", "os", "targets", "enabled"}
TARGETS = ("opencode", "claude", "copilot")
OSES = ("windows", "linux", "macos")
CTX_KEYS = ("AGENTIC_HOME", "AGENTIC_TOOLBOX", "AGENTIC_PROFILE", "OBSIDIAN_VAULT",
            "MEMPALACE_PALACE_PATH", "MEMPALACE_CMD")


# --------------------------------------------------------------------------- utils
def current_os():
    if sys.platform.startswith("win"):
        return "windows"
    return "macos" if sys.platform == "darwin" else "linux"


def layers_from_env():
    raw = os.environ.get("AGENTIC_LAYERS", "")
    return [Path(p) for p in raw.split(os.pathsep) if p.strip()]


def strip_jsonc(text):
    """Retire les commentaires // et /* */ hors chaînes (pour valider un .jsonc)."""
    out, i, n, in_str = [], 0, len(text), False
    while i < n:
        c = text[i]
        if in_str:
            out.append(c)
            if c == "\\" and i + 1 < n:
                out.append(text[i + 1]); i += 2; continue
            if c == '"':
                in_str = False
            i += 1
        elif c == '"':
            in_str = True; out.append(c); i += 1
        elif text.startswith("//", i):
            while i < n and text[i] != "\n":
                i += 1
        elif text.startswith("/*", i):
            end = text.find("*/", i + 2)
            i = n if end < 0 else end + 2
        else:
            out.append(c); i += 1
    return "".join(out)


def load_registry(layers):
    """Fusionne les registres des couches : une couche plus haute remplace un serveur
    du même nom ; {"enabled": false} dans une couche haute désactive celui du socle."""
    servers, origin = {}, {}
    for layer in layers:
        f = layer / "mcp" / "servers.json"
        if not f.is_file():
            continue
        data = json.loads(f.read_text(encoding="utf-8"))
        for name, spec in data.get("servers", {}).items():
            if name in servers and set(spec) <= {"enabled"}:
                servers[name] = {**servers[name], **spec}
            else:
                servers[name] = spec
            origin[name] = str(f)
    return servers, origin


class Context:
    def __init__(self, env=None):
        self.env = dict(os.environ if env is None else env)
        self.profile = self.env.get("AGENTIC_PROFILE") or "perso"
        self.os = current_os()

    def get(self, key):
        return self.env.get(key, "") or ""

    def subst(self, value):
        if isinstance(value, str):
            return re.sub(r"\{\{([A-Za-z0-9_]+)\}\}", lambda m: self.get(m.group(1)), value)
        if isinstance(value, list):
            return [self.subst(v) for v in value]
        if isinstance(value, dict):
            return {k: self.subst(v) for k, v in value.items()}
        return value


def skip_reason(spec, ctx):
    """Renvoie None si le serveur s'applique à ce poste, sinon la raison de l'exclusion."""
    if spec.get("enabled", True) is False:
        return "désactivé"
    profiles = spec.get("profiles", ["*"])
    p = ctx.profile
    if ("!" + p) in profiles or ("!client" in profiles and p != "perso"):
        return f"exclu du profil {p}"
    if not ("*" in profiles or p in profiles or ("client" in profiles and p != "perso")):
        return f"réservé aux profils {profiles}"
    oses = spec.get("os")
    if oses and ctx.os not in oses:
        return f"OS {ctx.os} hors {oses}"
    for req in spec.get("requires", []):
        if req == "palace" and not ctx.get("MEMPALACE_PALACE_PATH"):
            return "pas de palace sur ce poste"
        if req == "vault" and not ctx.get("OBSIDIAN_VAULT"):
            return "pas de vault sur ce poste"
        if req.startswith("env:") and not ctx.get(req[4:]):
            return f"variable {req[4:]} absente"
        if req.startswith("cmd:") and not shutil.which(req[4:]):
            return f"commande {req[4:]} introuvable"
    return None


def resolve(spec, ctx):
    """Spécification neutre résolue : {kind, command[], env{}, url, headers{}}."""
    s = ctx.subst(spec)
    if "url" in s:
        return {"kind": "http", "url": s["url"], "headers": s.get("headers", {})}
    cmd = s["command"]
    cmd = shlex.split(cmd) if isinstance(cmd, str) else list(cmd)
    if not cmd:
        raise ValueError("commande vide après substitution")
    return {"kind": "stdio", "command": cmd, "env": s.get("env", {})}


def to_opencode_env(value):
    if isinstance(value, str):
        return re.sub(r"\$\{([A-Za-z0-9_]+)\}", r"{env:\1}", value)
    if isinstance(value, dict):
        return {k: to_opencode_env(v) for k, v in value.items()}
    if isinstance(value, list):
        return [to_opencode_env(v) for v in value]
    return value


def fmt_opencode(r):
    if r["kind"] == "http":
        d = {"type": "remote", "url": r["url"], "enabled": True}
        if r["headers"]:
            d["headers"] = r["headers"]
    else:
        d = {"type": "local", "command": r["command"], "enabled": True}
        if r["env"]:
            d["environment"] = r["env"]
    return to_opencode_env(d)


def fmt_claude(r):
    if r["kind"] == "http":
        d = {"type": "http", "url": r["url"]}
        if r["headers"]:
            d["headers"] = r["headers"]
    else:
        d = {"type": "stdio", "command": r["command"][0], "args": r["command"][1:]}
        if r["env"]:
            d["env"] = r["env"]
    return d


def fmt_copilot(r):
    if r["kind"] == "http":
        d = {"type": "http", "url": r["url"], "tools": ["*"]}
        if r["headers"]:
            d["headers"] = r["headers"]
    else:
        d = {"type": "local", "command": r["command"][0], "args": r["command"][1:], "tools": ["*"]}
        if r["env"]:
            d["env"] = r["env"]
    return d


def select(layers, ctx):
    servers, _ = load_registry(layers)
    chosen, skipped = {}, {}
    for name, spec in servers.items():
        why = skip_reason(spec, ctx)
        if why:
            skipped[name] = why
            continue
        try:
            chosen[name] = (resolve(spec, ctx), spec.get("targets", list(TARGETS)))
        except (KeyError, ValueError) as e:
            skipped[name] = f"invalide ({e})"
    return chosen, skipped


# --------------------------------------------------------------------------- apply
def read_json(path, default):
    try:
        return json.loads(Path(path).read_text(encoding="utf-8"))
    except (FileNotFoundError, json.JSONDecodeError):
        return default


def write_text(path, text, dry):
    if dry:
        print(f"[dry-run] écrit {path}")
        return
    Path(path).parent.mkdir(parents=True, exist_ok=True)
    Path(path).write_text(text, encoding="utf-8")


def backup(path, dry):
    p = Path(path)
    if p.is_file() and not dry:
        shutil.copy2(p, str(p) + ".bak")


def run(cmd, dry):
    if dry:
        print("[dry-run] " + " ".join(shlex.quote(c) for c in cmd))
        return 0
    return subprocess.run(cmd, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL).returncode


def cmd_apply(a):
    ctx = Context()
    layers = layers_from_env()
    home = Path(ctx.get("AGENTIC_HOME") or Path.home() / ".agentic")
    state_file = home / "state.json"
    state = read_json(state_file, {})
    prev = state.get("mcp", {})
    chosen, skipped = select(layers, ctx)
    managed = {t: [n for n, (_, tg) in chosen.items() if t in tg] for t in TARGETS}

    # OpenCode : config entière rendue depuis le modèle
    if a.opencode_template and a.opencode_out:
        tpl = Path(a.opencode_template).read_text(encoding="utf-8")
        instr = [p for p in (a.instructions or "").split(os.pathsep) if p]
        oc_mcp = {n: fmt_opencode(r) for n, (r, tg) in chosen.items() if "opencode" in tg}
        out = (tpl.replace("__INSTRUCTIONS__", json.dumps(instr, ensure_ascii=False))
                  .replace("__MCP__", json.dumps(oc_mcp, indent=2, ensure_ascii=False)
                           .replace("\n", "\n  ")))
        json.loads(strip_jsonc(out))  # garde-fou : on n'écrit pas une config invalide
        backup(a.opencode_out, a.dry_run)
        write_text(a.opencode_out, out, a.dry_run)

    # Copilot (CLI + harnais Copilot de VS Code) : fusion dans mcp-config.json
    if a.copilot_out:
        cfg = read_json(a.copilot_out, {})
        servers = cfg.setdefault("mcpServers", {})
        for n in prev.get("copilot", []):
            servers.pop(n, None)
        for n, (r, tg) in chosen.items():
            if "copilot" in tg:
                servers[n] = fmt_copilot(r)
        backup(a.copilot_out, a.dry_run)
        write_text(a.copilot_out, json.dumps(cfg, indent=2, ensure_ascii=False) + "\n", a.dry_run)

    # Claude Code : portée user, via la CLI (elle gère son propre fichier)
    claude = shutil.which("claude") if a.claude else None
    if claude:
        for n in set(prev.get("claude", [])) | set(managed["claude"]):
            run([claude, "mcp", "remove", "--scope", "user", n], a.dry_run)
        for n, (r, tg) in chosen.items():
            if "claude" in tg:
                rc = run([claude, "mcp", "add-json", "--scope", "user", n,
                          json.dumps(fmt_claude(r))], a.dry_run)
                if rc:
                    print(f"⚠️  claude mcp add-json {n} a échoué (code {rc})", file=sys.stderr)
    elif a.claude:
        managed["claude"] = prev.get("claude", [])  # rien touché : on garde l'ancien état

    if not a.dry_run:
        state["mcp"] = managed
        write_text(state_file, json.dumps(state, indent=2) + "\n", False)

    print("MCP actifs : " + (", ".join(sorted(chosen)) or "aucun"))
    for n, why in sorted(skipped.items()):
        print(f"   ignoré  {n} : {why}")
    return 0


# --------------------------------------------------------------------------- lint
def parse_frontmatter(text):
    if not text.startswith("---"):
        return None
    end = text.find("\n---", 3)
    if end < 0:
        return None
    fm = {}
    for line in text[3:end].splitlines():
        m = re.match(r"^([A-Za-z_-]+):\s*(.*)$", line)
        if m:
            v = m.group(2).strip()
            if len(v) >= 2 and v[0] == v[-1] and v[0] in "\"'":
                v = v[1:-1]
            fm[m.group(1)] = v
    return fm


def lint_skills(root, errors):
    for skill_md in sorted(root.glob("**/skills/*/SKILL.md")):
        if any(part.startswith(".") or part in ("node_modules", "dist") for part in skill_md.parts):
            continue
        rel, d = skill_md.relative_to(root), skill_md.parent.name
        fm = parse_frontmatter(skill_md.read_text(encoding="utf-8-sig"))
        if fm is None:
            errors.append(f"{rel} : frontmatter YAML absent"); continue
        name, desc = fm.get("name", ""), fm.get("description", "")
        if not SKILL_NAME_RE.match(name) or len(name) > 64:
            errors.append(f"{rel} : name « {name} » invalide (minuscules, chiffres, tirets, ≤ 64)")
        if name != d:
            errors.append(f"{rel} : name « {name} » ≠ dossier « {d} »")
        if not desc or len(desc) > 1024:
            errors.append(f"{rel} : description absente ou > 1024 caractères")


def lint_registries(root, errors):
    for f in sorted(root.glob("**/mcp/servers.json")):
        if any(part.startswith(".") for part in f.relative_to(root).parts):
            continue
        rel = f.relative_to(root)
        try:
            data = json.loads(f.read_text(encoding="utf-8"))
        except json.JSONDecodeError as e:
            errors.append(f"{rel} : JSON invalide ({e})"); continue
        for name, s in data.get("servers", {}).items():
            where = f"{rel} [{name}]"
            if set(s) <= {"enabled"}:
                continue  # simple surcharge d'activation d'une couche inférieure
            unknown = set(s) - SERVER_KEYS
            if unknown:
                errors.append(f"{where} : clés inconnues {sorted(unknown)}")
            if ("command" in s) == ("url" in s):
                errors.append(f"{where} : il faut exactement un de « command » ou « url »")
            for o in s.get("os", []):
                if o not in OSES:
                    errors.append(f"{where} : os « {o} » inconnu")
            for t in s.get("targets", []):
                if t not in TARGETS:
                    errors.append(f"{where} : cible « {t} » inconnue")
            for r in s.get("requires", []):
                if r not in ("palace", "vault") and not re.match(r"^(env|cmd):\S+$", r):
                    errors.append(f"{where} : requires « {r} » inconnu")
            blob = json.dumps({k: s.get(k) for k in ("env", "headers")})
            if re.search(r'"(sk-|ghp_|github_pat_|xox[bp]-|AKIA)[A-Za-z0-9_-]{8,}', blob):
                errors.append(f"{where} : ressemble à un secret en clair — utilise ${{NOM}}")


def cmd_lint(a):
    root = Path(a.root).resolve()
    errors = []
    lint_skills(root, errors)
    lint_registries(root, errors)
    for e in errors:
        print("❌ " + e)
    print(f"{'❌' if errors else '✅'} lint : {len(errors)} erreur(s)")
    return 1 if errors else 0


# --------------------------------------------------------------------------- package
def cmd_package(a):
    out = Path(a.out)
    out.mkdir(parents=True, exist_ok=True)
    skills = {}
    for layer in [Path(p) for p in a.layers]:
        for d in sorted((layer / "skills").glob("*/")):
            if (d / "SKILL.md").is_file():
                skills[d.name] = d  # une couche haute remplace un skill du même nom
    for name, d in sorted(skills.items()):
        z = out / f"{name}.zip"
        with zipfile.ZipFile(z, "w", zipfile.ZIP_DEFLATED) as zf:
            for f in sorted(d.rglob("*")):
                if f.is_file() and "__pycache__" not in f.parts and f.suffix != ".pyc":
                    zf.write(f, Path(name) / f.relative_to(d))
        print(f"📦 {z}")
    print(f"{len(skills)} skill(s) prêts à téléverser sur claude.ai (Réglages → Capacités → Skills).")
    return 0


def main(argv=None):
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = p.add_subparsers(dest="cmd", required=True)
    ap = sub.add_parser("apply")
    ap.add_argument("--opencode-template")
    ap.add_argument("--opencode-out")
    ap.add_argument("--instructions", help="fichiers d'instructions OpenCode, séparés par os.pathsep")
    ap.add_argument("--copilot-out")
    ap.add_argument("--claude", action="store_true", help="configurer Claude Code via sa CLI")
    ap.add_argument("--dry-run", action="store_true")
    lp = sub.add_parser("lint")
    lp.add_argument("root", nargs="?", default=".")
    pp = sub.add_parser("package")
    pp.add_argument("--out", default="dist/claude-ai-skills")
    pp.add_argument("layers", nargs="+")
    a = p.parse_args(argv)
    return {"apply": cmd_apply, "lint": cmd_lint, "package": cmd_package}[a.cmd](a)


if __name__ == "__main__":
    sys.exit(main())
