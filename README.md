# seg

**seg** is a logic coprocessor for agentic streams, set up per task in seconds. It holds logical structure outside the context window as state evolves: rules, conflicts, trust tiers, and rollbacks live in the engine, cutting token cost and lifting accuracy even on small models.

Accuracy and stability gains scale with complexity: modest on short prompts, up to several-fold on [long, stateful](https://seg.relog.run/notes/orbit/) or [contradiction-heavy](https://seg.relog.run/notes/small-models/) workflows.

Website: [seg.relog.run](https://seg.relog.run)

## Install

**macOS & Linux:**
```bash
curl -fsSL https://raw.githubusercontent.com/relogrun/seg/main/install.sh | sh
```

**Windows (PowerShell):**
```powershell
irm https://raw.githubusercontent.com/relogrun/seg/main/install.ps1 | iex
```

### Manual download

Prebuilt binaries for macOS, Linux, and Windows are available on [GitHub Releases](https://github.com/relogrun/seg/releases).

If you download the macOS binary manually via a browser, clear Gatekeeper quarantine once before running:
```bash
xattr -d com.apple.quarantine ./segd
```

### Combinatorial search (optional)

Install [clingo](https://potassco.org/clingo/) to enable `segd solve --asp`.

## Agent setup

`segd` ships its full agent guide and JSON schemas inside the binary:

```bash
segd guide --skill > SKILL.md
segd init
```

Point your agent to `SKILL.md` (or tell it to run `segd guide`) and start sessions with `segd context --json`.

## Quick example

```bash
mkdir -p /tmp/segd-demo && cd /tmp/segd-demo
segd init
segd assert auth/jwt status deprecated --tier 1 --source policy
segd assert billing auth-mode jwt --tier 2 --source scanner
segd patch --stdin <<'EOF'
{"rules":[{"name":"legacy-auth","from":[{"entity":"?s","attribute":"auth-mode","value":"jwt"},{"entity":"auth/jwt","attribute":"status","value":"deprecated"}],"to":{"entity":"?s","attribute":"auth-risk","value":"high"}}],"commits":[{"name":"no-high-risk-prod","rank":"hard","from":[{"entity":"?s","attribute":"env","value":"prod"},{"entity":"?s","attribute":"auth-risk","value":"high"}],"to":false}]}
EOF
segd what-if billing env prod   # exit 2 -> BLOCKED
segd retract --source scanner   # cascades derived risk away
segd what-if billing env prod   # exit 0 -> ALLOWED
```

## Docs

```bash
segd help            # commands & exit codes
segd help <command>  # flags & examples
segd help env        # environment variables & limits
segd guide           # full agent guide
segd schema --json   # machine-readable JSON contract
```

## License

See [LICENSE](LICENSE).
