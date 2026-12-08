# fml.md

An agent skill, and the site that hands it out. Works in Claude Code, opencode,
Codex CLI and Hermes — it's a `SKILL.md`, so anything that reads those can run it.

**fml** is the senior engineer who has been on call for nine days. Visibly
annoyed, relentlessly professional, brutally short. Asked a question, it points
at the line. Asked for a change, it ships the diff. No preamble, no summary, no
comments in the code.

## Layout

| Path | What |
| --- | --- |
| `.claude/skills/fml/SKILL.md` | The skill. Source of truth. |
| `assets/commands/fml.opencode.md` | The `/fml` slash command for opencode. |
| `public/` | The site. Static, no framework. |
| `public/install` | POSIX `sh` installer served at `fml.md/install`. |
| `public/install.ps1` | The Windows equivalent. |
| `scripts/build.mjs` | Copies the two files above into `public/fml/` so they're downloadable, and wraps the skill as `fml.output-style.md`. |
| `wrangler.jsonc` | Cloudflare Workers static-assets config. |

`public/fml/` is generated and gitignored — edit the originals in `.claude/`.

## Local

```sh
npm install
npm run dev        # build + wrangler dev on http://localhost:8787
```

## Deploy

```sh
npm run deploy     # build + wrangler deploy
```

First deploy lands on `fml-md.<subdomain>.workers.dev`. To put it on the real
domain:

1. Cloudflare dashboard → **Add a site** → `fml.md`, then point the registrar's
   nameservers at Cloudflare and wait for the zone to go **Active**.
2. Uncomment the `routes` block in `wrangler.jsonc`.
3. `npm run deploy`.

Alternatively, wire the repo to Cloudflare Pages with build command
`npm run build` and output directory `public`.

## Using the skill

Inside this repo it's already live — `/fml <question>`. Elsewhere:

```sh
curl -fsSL https://fml.md/install | sh
```

```powershell
irm https://fml.md/install.ps1 | iex
```

With no argument it installs for Claude Code. Name another harness to install it
there instead:

```sh
curl -fsSL https://fml.md/install | sh -s -- opencode
curl -fsSL https://fml.md/install | sh -s -- codex
curl -fsSL https://fml.md/install | sh -s -- hermes
```

Each one has its own layout, so the installer picks the paths:

| Harness | Global | In a repo | Invoke |
| --- | --- | --- | --- |
| Claude Code | `~/.claude` | `./.claude` | `/fml` |
| opencode | `~/.config/opencode` | `./.opencode` | `/fml` |
| Codex CLI | `~/.agents` | `./.agents` | `$fml` |
| Hermes | `~/.hermes` | `./.hermes` | `/fml` |

The skill lands in `<root>/skills/fml/SKILL.md` everywhere. opencode also gets a
`<root>/commands/fml.md`, since it doesn't list skills as slash commands. Claude
Code, Codex and Hermes surface the skill directly, so there's nothing to add.

Claude Code also gets `<root>/output-styles/fml.md` — the same rules as an
output style, so they apply to every reply instead of only after `/fml`. It does
nothing until you pick it: `/config` → Output style → `fml`, or
`"outputStyle": "fml"` in `settings.json`.

opencode has no output styles of its own, but the
[opencode-output-styles](https://github.com/capyBearista/opencode-plugins) plugin
adds them. The installer asks whether you want that (`--style` / `--no-style`,
or `$env:FML_STYLE='yes'` / `'no'` on Windows; with no terminal it skips it). On
yes it writes `<root>/output-styles/fml.md` and adds the plugin to the global
`~/.config/opencode/opencode.json(c)`, even with `--local`. It inserts only that
one entry, so the rest of the file, comments included, stays as it was, and it
creates the file if there isn't one. Then `/output-style fml`. The plugin needs
opencode 2.2 or newer; on anything older, or when `opencode` isn't on the PATH,
the installer still installs everything and tells you to `opencode upgrade`.
Codex and Hermes have no output styles.

The installer asks whether you want it globally (every project) or in this repo
only. Skip the question with `--global` / `--local`:

```sh
curl -fsSL https://fml.md/install | sh -s -- opencode --local
```

PowerShell has no argument passing through `iex`, so it reads `$env:FML_SCOPE`
(`global` or `local`) and `$env:FML_AGENT` (`claude`, `opencode`, `codex`,
`hermes`) instead:

```powershell
$env:FML_AGENT='codex'; irm https://fml.md/install.ps1 | iex
```

Both honour `FML_BASE` for testing against a local `wrangler dev`:

```sh
curl -fsSL http://127.0.0.1:8787/install | FML_BASE=http://127.0.0.1:8787 sh -s -- --local
```

The prompt reads from `/dev/tty`, so it still works through a pipe. With no
terminal at all (CI), it says so and installs globally.
