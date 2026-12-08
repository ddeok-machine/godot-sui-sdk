# Godot Sui SDK — Project Log 002 (M0: spike 1b stage 2, HTTPS connect page)

**Dates:** 2026-12 (session ended 2026-12-08, Asia/Seoul)
**Mode:** DEV
**Repo:** `ddeok-machine/godot-sui-sdk` (public, MIT)
**Previous log:** `godot-sui-sdk-project-log-001.md`
**Labels:** ✅ decided · 🟡 suggested · ❓ open · 🔍 verify · ⚖️ for a professional

> **Read this first in every new SDK session.** Then read log 001 and `docs/roadmaps/godot-sui-sdk-master-roadmap.md` for anything this log doesn't change. This log beats both where they differ.

---

## 0. Summary

- **Spike 1b stage 2: PASS (Brave gate).** The connect page is hosted on GitHub Pages over HTTPS. A native Godot build opened it in Brave, Slush signed a testnet transfer, and the digest came back to the game on `127.0.0.1`. It returned by fetch POST when the browser allowed loopback access, and by GET redirect when it didn't. The game verified the digest on-chain each time.
- Browser target changed: **Brave first; Chromium and Firefox supported; Chrome not a target.**
- Chrome's Private Network Access, the plan in log 001, has been replaced in Chromium by **Local Network Access** (a permission prompt). The connect page was reworked for it.
- Publishing: manual-only GitHub Actions workflow, path `/spikes/connect/`. Hosted files match the local build byte for byte.
- Tests: **58/58 pass** on Windows; Linux CI green on the code commits.
- Firefox and Chromium matrix rows **deferred** to the SDK's finishing pass.
- Next: spike 3 (zkLogin, self-hosted prover), then spike 2 (Android).

## 1. Decisions made this session

| # | Decision | Status |
|---|---|---|
| 1 | Optimise for **Brave**, then Chromium and Firefox. **Chrome is not a target** (privacy; no official Linux build on the user's setup) | ✅ |
| 2 | Connect page hosted on **GitHub Pages**, testnet only, at `/spikes/connect/` | ✅ |
| 3 | Pages workflow is **manual only** (`workflow_dispatch`), source = GitHub Actions | ✅ |
| 4 | Firefox included in the browser set (via the Slush web app) | ✅ |
| 5 | Firefox and Chromium matrix rows deferred to the finishing pass; stage 2 gate passes on Brave alone | ✅ |
| 6 | **No attribution trailers** (`Co-Authored-By`, `Claude-Session` or similar) in any commit message, ever | ✅ rule |
| 7 | Claude Code prompts stay under 5 KiB; split into lettered sections (A1, A2, …) | ✅ rule |
| 8 | Never install look-alike "Slush" browser add-ons; on Firefox use the Slush web app | ✅ |

## 2. Deviations from the master roadmap and log 001

| Source | Was | Now |
|---|---|---|
| Log 001 §8, §7 item 1 | Stage 2 tests "Chrome Private Network Access" | PNA is replaced by **Local Network Access** in Chromium; the stage tests LNA and Brave's equivalent setting. Chrome itself is untested by decision |
| Log 001 §4.3 | Connect page: fetch POST first, redirect fallback | Adds a **permission probe**, a 60 s fetch timeout, an immediate redirect when the permission is `denied`, a visible return link, and **query stripping** after validation |
| Log 001 §4.3 | Loopback server sends `Access-Control-Allow-Private-Network: true` | Kept, but marked deprecated in a code comment. It does no harm |
| Log 001 §4.3 | Game always opened the localhost page | Game takes `--connect-url=<https page>` after `--`; strict parser; localhost page stays the default |
| Roadmap (browser support) | Chrome implied as the reference browser 🔍 | Brave is the reference browser |

## 3. Facts verified this session

| Fact | Source |
|---|---|
| Chromium replaced Private Network Access with **Local Network Access**, a permission prompt, launched in Chrome 142 | Chrome developer blog (updated 2025-09-29) |
| The LNA permission is split into `local-network` and `loopback-network` (Chrome 145). Never query the name `local-network-access` | blink-dev Intent to Extend |
| `fetch(..., { targetAddressSpace: 'loopback' })` is Chromium-only | Chrome developer docs |
| `Access-Control-Allow-Private-Network` is deprecated with PNA | Chrome developer docs |
| Brave has had a localhost permission since 1.54 | Brave docs/GitHub |
| Slush's window-wallet-core sends `window.location.href` (query included) to the Slush web app in the popup fragment | Slush source |
| `workflow_dispatch` workflows must be on the default branch to start from the UI | GitHub docs |
| Pages deploy via Actions needs Settings → Pages → Source = **GitHub Actions** | GitHub docs + this session (no run existed until it was set and started) |
| Testnet faucet: use the web faucet `faucet.sui.io` | Sui docs |
| `OS.get_cmdline_user_args()` returns arguments after `--` | Godot ClassDB |
| **Brave maps the `loopback-network` permission to its "Apps on device" site setting.** "Local network" at default did not block `127.0.0.1` | Observed (rows 2–3). Not documented by Brave 🔍 |
| Brave site settings list both **Local network** and **Apps on device** (Linux and Windows) | Observed |

Unverified and still marked 🔍: Firefox's local-network permission rollout (conflicting reports, versions 149–151); the CSP's behaviour with the Slush web-app popup; whether the Pages deploy job needs `actions: read`.

## 4. What was built

### 4.1 Connect page (`js/src/connect.ts`, `js/connect.html`)
- `probeLoopbackPermission()` queries `{name: 'loopback-network'}` in a try/catch and returns `'unsupported'` on error. The page shows "Loopback permission: <state>" with a hint for `prompt` and `unsupported`.
- `returnToGame()`: shows the return link first. Redirects at once if the permission is `denied`. Otherwise sends a fetch POST with `targetAddressSpace: 'loopback'` and a 60 s timeout. On success it shows "fetch POST delivered"; on failure it shows the reason and redirects.
- After validation, `history.replaceState` strips the query string, so Slush's popup doesn't receive `state` and the port. The page warns that reloading loses the request.
- `connect.html`: TESTNET SPIKE banner, `noindex`, `referrer: no-referrer`, a CSP meta tag (`connect-src 'self' http://127.0.0.1:*`, no inline script), hidden `#return-link`.
- Validation unchanged: testnet only, `action=transfer`, self-transfer, 0.1 SUI cap, state and port checks.

### 4.2 Build and staging
- `js/scripts/stage-connect.mjs` (Node built-ins only): copies the page and bundle to an output folder (default `build/connect`), refuses dangerous targets (js folder, repo root, `node_modules`, `.git`, symlinks resolved), prints size and SHA-256.
- `js/package.json`: `stage:connect` script.
- `spikes/desktop_handoff/build.ps1` (new) and `build.fish` (updated): `npm ci`, build, stage, with exit-code checks.

### 4.3 Game side (`spikes/desktop_handoff/`)
- `handoff_url.gd`: `origin_of` normalised like a browser `Origin` (lowercase, default port dropped). `parse_connect_url()` accepts only `https://host[:port]/path` or `http://localhost|127.0.0.1:<port>/path`, and rejects whitespace, `\`, `@`, `?`, `#`, other schemes.
- `loopback_server.gd`: result carries `method` (POST or GET). New `rejected(reason, origin)` signal for bad host, origin, state, digest and method. It never logs state or digest; the origin is sanitised and cut to 80 characters.
- `desktop_handoff.gd`: chooses the page from `--connect-url` and logs the page, allowed origin, rejections and the delivery method.

### 4.4 Publishing (`.github/workflows/pages.yml`)
- `workflow_dispatch` only. Top-level `contents: read`; the deploy job alone gets `pages: write` and `id-token: write`. All actions pinned by commit SHA.
- Build: Node 22, `npm ci`, `npm audit --audit-level=high`, build, stage to `_site/spikes/connect/`, a `noindex` `_site/index.html`. Asserts exactly three files. Writes sizes and hashes to the job summary.
- `.gitignore`: `_site/`.
- Live URL: `https://ddeok-machine.github.io/godot-sui-sdk/spikes/connect/connect.html`

### 4.5 Docs
`spikes/README.md`: new section "Spike 1b stage 2: HTTPS connect page" (local build, publishing, launching against the hosted page, browser notes, results matrix template, wrong-origin check, known limitations, stage 2 gate).

### 4.6 Tests
58 headless tests (27 from log 001 + 31 new for URL parsing, origin normalisation, the connect-URL parser, rejection signals and the delivery method). All pass on Windows. Linux CI green on `0ab86e1` and `1de16c6`.

### 4.7 Commits (on `main`)
1. `0ab86e1`: connect page LNA rework, staging script, game-side parsing and logging, tests.
2. `1de16c6`: Pages workflow, README stage 2 section, `.gitignore`.
3. `952112a`: README corrections (verified browser notes, two-terminal steps, Brave gate).

`wip/stage2-prep` points at the same commit as `main`.

## 5. Stage 2 results

**Hosted build check:** the SHA-256 of all three served files matches the local Windows build exactly (`connect.html` `be9c486d…`, `connect.js` `844ed18b…`, `index.html` `006590ab…`). The Windows build and the Linux CI build are reproducible.

| Row | OS | Browser | Brave setting for the site | Page state | Delivery | Verify | Notes |
|---|---|---|---|---|---|---|---|
| 1 | Linux (CachyOS) | Brave | First visit (default) | not recorded | GET redirect | SUCCESS | Brave showed an Allow / Don't allow prompt; answer not recorded |
| 2 | Windows 11 | Brave | Apps on device = Allow; Local network = default | `granted` | **fetch POST** | SUCCESS | "fetch POST delivered" shown |
| 3 | Windows 11 | Brave | Apps on device = Block | not recorded | **GET redirect** | SUCCESS | "not indexed yet (1/8)", then verified |
| 4 | Windows 11 | curl | n/a | n/a | n/a | n/a | Wrong origin: `403 bad origin`; log: `rejected request: bad origin (origin https://other.example)` |

Testnet digests: row 1 `GoSehTAVbRHRJBoyQ1xGBASjNNDYDQspR6CRQiS6um8X`, row 2 `FyNRZrWZ6Mb5XtxFgQ1PzkjfRiUMojJ6Sg3wfXMow5Vc`, row 3 `Dt9pbbRqnfwqCuG8DAMMnJzFKCBhHVjRsgXeRKhJLjjB`.

**Stage 2 gate: PASS on Brave** (POST when allowed, GET fallback when blocked, wrong origin refused and logged).

Observations:
- The 403 response's `Access-Control-Allow-Origin` names only the allowed origin; it never echoes the caller's.
- `Access-Control-Allow-Private-Network: true` still appears on refusals. It is harmless; no fix planned.
- Slush warned that the page was a **"potentially malicious site"** before connecting (unlisted dapp on a shared `github.io` origin).

## 6. Environment

- **Laptop (CachyOS, fish):** Godot 4.7.2 (Arch build, `/usr/bin/godot`); Brave and Firefox installed; Chromium not installed. `build.fish` never run on Linux.
- **PC (Windows 11, PowerShell):** Godot 4.7.2 official, console executable in a folder named like the exe; Brave and Firefox installed.
- The project file is at the repo root. Spike launch: `godot --path . res://spikes/desktop_handoff/desktop_handoff.tscn -- --connect-url=<url>`.
- Test wallets: testnet only. No keys or recovery phrases in chat, Claude Code or files.

## 7. Lessons

- A workflow showing as "active" doesn't mean it ran. Check the runs list (`/actions/workflows/<file>/runs`); an empty `workflow_runs` means it never started.
- Set Pages Source to GitHub Actions **before** the first run, or the deploy job fails.
- `$godot` and other PowerShell variables don't survive a new window. Set them again.
- On Windows, the Godot zip extracts to a folder named like the exe. Use the `_console.exe` inside it.
- In PowerShell, use `curl.exe`, not `curl` (an alias). Replace `<port>` with the real port; it changes every launch.
- GraphQL indexing lags behind execution. Verification must retry (seen at 1/8 in rows 3 and log 001).
- Record which button was pressed on a browser prompt; row 1 lost that.
- Never add attribution trailers to commits. If one slips into an unpushed commit, `git reset HEAD~1` and recommit.

## 8. Open items

1. 🟡 **Check the digest's content before M2.** The game accepts any digest with `SUCCESS`. It must check sender, recipient and amount against the request.
2. 🟡 **Move `state` and the port into the URL fragment.** In the query string, the page host's logs can see them.
3. 🟡 **Production connect page on its own domain**, to avoid the shared `github.io` origin and Slush's "potentially malicious site" warning. Slush's listing or review process 🔍.
4. 🟡 SDK docs: tell developers to expect the Slush warning on test pages, and that Brave's **Apps on device** setting controls loopback access.
5. ❓ Firefox rows (Slush web app), including Firefox's local-network permission 🔍. Deferred.
6. ❓ Chromium rows (`loopback-network` prompt). Deferred.
7. ❓ Brave on Linux with explicit Allow and Block. Deferred; the Windows rows cover the logic.
8. ❓ Brave: does "Local network" = Allow with "Apps on device" at default ever allow `127.0.0.1`? Not tested.
9. 🔍 CSP with the Slush web-app popup (Firefox path).
10. 🔍 Whether the Pages deploy job needs `actions: read` (it deployed without it).
11. ❓ No CI run seen for `952112a` (README-only change).
12. ❓ `build.fish` untested on Linux.
13. ❓ Fill in the README results matrix from §5 (via a Claude Code prompt, if wanted).
14. Carried from log 001: spike 3, spike 2, CONTRIBUTING and code of conduct, minimum Godot version, architecture spec and API design, `typescript` dev dependency, `run/main_scene` move, grant details 🔍, gas sponsor sustainability, donation address, org handle, mattinfra reply.

## 9. Next

1. **Spike 3: zkLogin with a self-hosted prover.** Plan first: prover hardware needs (memory, CPU, zkey size) 🔍, the OAuth setup the user must do, salt handling, session key lifetime. No prompt until approved.
2. Spike 2: Android round trip.
3. Finishing pass: Firefox and Chromium rows, items 5–9.
4. Then the spec and API design, and the M0 gate.
