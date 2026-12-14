# seg

**seg** is a logic coprocessor for agentic streams, set up per task in seconds. It holds logical structure outside the context window as state evolves: rules, conflicts, trust tiers, and rollbacks live in the engine, cutting token cost and lifting accuracy even on small models.

Accuracy and stability gains scale with complexity: modest on short prompts, up to several-fold on [long, stateful](https://seg.relog.run/notes/orbit/) or [contradiction-heavy](https://seg.relog.run/notes/small-models/) workflows.

Website: [seg.relog.run](https://seg.relog.run)

---

## Install

### Quick install (recommended)

**macOS & Linux:**
```bash
curl -fsSL https://raw.githubusercontent.com/relogrun/segd/main/install.sh | sh
```

**Windows (PowerShell):**
```powershell
irm https://raw.githubusercontent.com/relogrun/segd/main/install.ps1 | iex
```

Re-run the same command to upgrade (skips download if already up to date; pass `sh -s -- --check` or set `$env:SEGD_CHECK=1` to check without installing).

### Manual download (from [GitHub Releases](https://github.com/relogrun/segd/releases))

Available builds: `aarch64-apple-darwin`, `x86_64-apple-darwin`, `x86_64-unknown-linux-musl`, `aarch64-unknown-linux-musl`, `x86_64-pc-windows-msvc`.

**macOS (if downloaded via browser):**
```bash
shasum -a 256 -c SHA256SUMS --ignore-missing
tar -xzf segd-v0.1.0-aarch64-apple-darwin.tar.gz
chmod +x segd
xattr -d com.apple.quarantine ./segd   # clear macOS Gatekeeper quarantine on unsigned binary
mv segd /usr/local/bin/segd
segd --version
```

**Linux (static musl — works on any distro / Alpine / Docker):**
```bash
tar -xzf segd-v0.1.0-x86_64-unknown-linux-musl.tar.gz
chmod +x segd
sudo mv segd /usr/local/bin/segd
segd --version
```

**Optional:** install [clingo](https://potassco.org/clingo/) (`brew install clingo` / `apt install gringo`) if you want `segd solve --asp` combinatorial search over live `.segd/` state.

---

## Connect to Any Agent (No MCP, No Daemon)

`segd` ships its full agent manual and JSON schemas inside the binary:

```bash
# Export ready-to-use SKILL.md for Claude Code, Cursor, Codex, Antigravity, etc.
segd guide --skill > SKILL.md

# Initialize a local .segd/ store in your project
segd init
```

Point your agent to `SKILL.md` (or tell it to run `segd guide`) and call `segd context --json` at session start.

---

## Built-in Docs & Configuration

```bash
segd help            # command overview & exit codes
segd help <command>  # usage, t1-guard behavior, and copy-paste examples
segd help env        # SEGD_* env vars & .segd/limits.json keys
segd guide           # full agent manual (epistemic model, 9 builtin logics, rules, ASP)
segd schema --json   # machine-readable JSON contract & limits schema
```

---

## 30-Second Smoke Test

```bash
mkdir -p /tmp/segd-demo && cd /tmp/segd-demo
segd init
segd assert auth/jwt status deprecated --tier 1 --source policy
segd assert billing auth-mode jwt --tier 2 --source scanner
segd patch --file /path/to/examples/policy_patch.json
segd what-if billing env prod          # exit 2 -> BLOCKED
segd retract --source scanner          # cascades derived risk away
segd what-if billing env prod          # exit 0 -> ALLOWED
segd context
```

---

## License

See [LICENSE](LICENSE). For commercial or team licensing, contact `hello@relog.run`.
