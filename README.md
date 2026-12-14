# seg

**seg** is a logic coprocessor for agentic streams, set up per task in seconds. It holds logical structure outside the context window as state evolves: rules, conflicts, trust tiers, and rollbacks live in the engine, cutting token cost and lifting accuracy even on small models.

Accuracy and stability gains scale with complexity: modest on short prompts, up to several-fold on [long, stateful](https://seg.relog.run/notes/orbit/) or [contradiction-heavy](https://seg.relog.run/notes/small-models/) workflows.

Website: [seg.relog.run](https://seg.relog.run)

## Install

**macOS & Linux:**
```bash
curl -fsSL https://raw.githubusercontent.com/relogrun/segd/main/install.sh | sh
```

**Windows (PowerShell):**
```powershell
irm https://raw.githubusercontent.com/relogrun/segd/main/install.ps1 | iex
```

Re-run the same command to upgrade.

### Manual download

Prebuilt binaries for macOS, Linux, and Windows are available on [GitHub Releases](https://github.com/relogrun/segd/releases).

If you download the macOS binary manually via a browser, clear Gatekeeper quarantine once before running:
```bash
xattr -d com.apple.quarantine ./segd
```

Optional: install [clingo](https://potassco.org/clingo/) for combinatorial search (`segd solve --asp`).

## Connect to an Agent

`segd` ships its full agent guide and JSON schemas inside the binary:

```bash
segd guide --skill > SKILL.md
segd init
```

Point your agent to `SKILL.md` (or tell it to run `segd guide`) and start sessions with `segd context --json`.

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
