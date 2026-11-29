# Godot Sui SDK — Project Log 001 (M0: repo, spikes 1a and 1b)

**Dates:** 2026-11-15 to 2026-11-30 (Asia/Seoul)
**Mode:** DEV
**Repo:** `ddeok-machine/godot-sui-sdk` (public, MIT)
**Previous log:** none (first log)
**Labels:** ✅ decided · 🟡 suggested · ❓ open · 🔍 verify · ⚖️ for a professional

> **Read this first in every new SDK session.** Then read `docs/roadmaps/godot-sui-sdk-master-roadmap.md` for anything this log doesn't change. This log beats the roadmap where they differ.

---

## 0. Summary

- Master roadmap written and approved; committed to `docs/roadmaps/`.
- Repo scaffolded: addon stub, headless test runner, CI, docs folders, `CLAUDE.md`.
- **Spike 1a (web signing): PASS.** A single-threaded Godot web export connected Slush through JavaScriptBridge, read a balance over GraphQL and sent a testnet transfer.
- **Spike 1b (desktop handoff): PASS from localhost.** A native Godot build opened the connect page in the system browser; Slush signed; the digest came back over `127.0.0.1`; the game verified it on-chain over GraphQL.
- Tests: **27/27 pass** on Linux and Windows.
- Next: spike 1b stage 2 (HTTPS page, Chrome Private Network Access), then spike 3 (zkLogin, self-hosted prover), then spike 2 (Android).

## 1. Decisions made this session

| # | Decision | Status |
|---|---|---|
| 1 | The SDK is generic, for every Godot developer. NHMH is one user of it | ✅ |
| 2 | Architecture option B: GDScript core + wallet bridge; native layer optional later | ✅ |
| 3 | **Licence: MIT** (the repo is public with an MIT `LICENSE`) | ✅ |
| 4 | v1.0 platforms: Web, Windows, Linux, Android, **macOS** (moves to "later" if it delays too much). iOS a maybe | ✅ |
| 5 | In-game zkLogin allowed (temporary session key, no permanent key or recovery phrase) | ✅ |
| 6 | Opt-in `KeypairSigner` for tools, bots and tests; off by default; never used in NHMH games | ✅ |
| 7 | **No paid services as defaults.** Enoki is at most an optional adapter. zkLogin default = self-hosted prover; gas default = self-hosted reference sponsor | ✅ |
| 8 | A sustainable gas sponsor system is required | ✅ need · ❓ how |
| 9 | DDEOK continues on its own track; the SDK never waits on it. The showcase uses a generic demo item contract | ✅ |
| 10 | Repo name `godot-sui-sdk` (VAR-META already uses `Sui-Godot-SDK`) | ✅ |
| 11 | Godot pinned to 4.7.2 | ✅ |
| 12 | Donations to be encouraged (SUI, DEEP, WAL, USDC, USDsui); address to be added later | ✅ intent · ❓ address |
| 13 | **No personal details about the user, friends or family in any project document** | ✅ rule |

## 2. Deviations from the master roadmap

| Roadmap | Was | Now |
|---|---|---|
| §4, §7 M0 spike 3, §11 | Enoki adapter first for zkLogin; Enoki/Shinami adapters for gas | Enoki is paid: **self-hosted zkLogin prover** (Mysten's free Docker images) is the default; Enoki optional only |
| §10 | Licence ❓ | **MIT ✅** |
| §2 | Repo private until licence decided | Repo public from the start |
| §9 | VAR-META transport 🔍 | **Confirmed dead:** Rust2C depends on legacy `sui-sdk` and `sui-json-rpc-types` (JSON-RPC stack) |
| §3 principle 7 | TS SDK 2.x assumed | `@mysten/sui` is now **3.0.1** (JSON-RPC transport removed in 3.0.0) |

## 3. Facts verified this session

| Fact | Source |
|---|---|
| JSON-RPC disabled on Foundation mainnet nodes late July 2026; removed from full-node code mid-October 2026 | Sui docs; Chainstack |
| Testnet GraphQL endpoint: `https://graphql.testnet.sui.io/graphql` | Sui docs (user-confirmed) |
| GraphQL balance query: `address(address:$a){ balance(coinType:"0x2::sui::SUI"){ totalBalance } }`; `totalBalance` is a string | Live introspection (Claude Code) |
| GraphQL `transaction(digest)` → `effects.status` enum `SUCCESS`/`FAILURE`; unknown digest → `null` | Live introspection |
| Godot 4.7.2 is current; JavaScriptBridge has `eval`, `get_interface`, `create_callback` | Godot ClassDB |
| `TCPServer.listen(0, "127.0.0.1")` + `get_local_port()` gives an ephemeral port | Godot ClassDB + tests |
| gdext is MPL-2.0; sui-rust-sdk is Apache-2.0 | docs.rs; GitHub |
| Slush extension and app work through the Wallet Standard; `@mysten/slush-wallet` only needed for the Slush web app | Sui docs |
| Explorer link `https://suiscan.xyz/testnet/tx/<digest>` works | User test |
| mattinfra's April 2026 forum post plans a Rust GDExtension SDK; no repo or grant outcome found | Sui forum |
| Sui grants: small initial grant + milestones, 10k–100k **SUI** (currency 🔍) | Sui forum |

## 4. What was built

### 4.1 Repo skeleton
`project.godot`, `addons/sui_sdk/` (plugin stub), `js/`, `spikes/`, `docs/logs/`, `docs/specs/`, `docs/roadmaps/`, `tests/run_tests.gd` (headless runner), `.github/workflows/ci.yml` (Godot 4.7.2 Linux, verified asset name), `.gitignore`, `.gitattributes`, `README.md`, `CLAUDE.md`, `LICENSE` (MIT).

### 4.2 Spike 1a: web signing (`spikes/web_signing/`, `js/src/bridge.ts`)
- `js/`: `@mysten/sui` 3.0.1, `@mysten/wallet-standard` 0.22.1, `@mysten/slush-wallet` 2.0.1, esbuild 0.28.2. Bundle `sui_bridge.js` ≈ 269 KB (≈ 58 KB gzipped). npm audit: 0 vulnerabilities.
- `window.SuiBridge`: `listWallets`, `connect` / `connectWallet` (alias, in case `connect` is shadowed by `Object.connect`), `signAndExecuteTransfer`.
- GDScript scene: Connect, Refresh balance (GraphQL via `HTTPRequest`, no JS), Send 0.001 SUI to self.
- `export_presets.cfg`: Web, threads off, head include loads the bundle.
- **Result: PASS** (user test, Linux, Slush).

### 4.3 Spike 1b: desktop handoff (`spikes/desktop_handoff/`, `js/src/connect.ts`, `js/connect.html`)
- `js/src/wallet.ts` shared by both pages.
- `loopback_server.gd`: binds `127.0.0.1` only, ephemeral port; OPTIONS/POST/GET `/cb`; CORS + `Access-Control-Allow-Private-Network: true`; state compared in constant time; Host and Origin checks (anti DNS rebinding); base58 digest check; closes after one valid callback, 5 minutes, or Cancel.
- `handoff_url.gd`, `tx_verify.gd` (GraphQL status, up to 8 retries 2 s apart).
- Connect page: testnet only, `action=transfer` only, amount capped at 0.1 SUI; fetch POST first, redirect fallback, digest always shown.
- **Result: PASS from localhost.** Test digest `5pbsQkqJWP9qXs2beUa5kbQZSgP9T3e2TDiN796Rn1c9`: delivered via fetch POST; "not indexed yet (1/8)" then `VERIFIED: status SUCCESS`.

### 4.4 Tests
27 headless tests: plugin (3), GraphQL parser (4), handoff URL, loopback server (real sockets, including refusal on non-loopback addresses), transaction verify. `run_tests.gd` now awaits each test and runs in `_initialize`.

### 4.5 Commits
1. Scaffold (skeleton, CI, docs, roadmap).
2. Spike 1a.
3. Spike 1b.
Hashes not recorded 🔍.

## 5. Environment

- **Laptop (CachyOS, fish):** Godot 4.7.2 (Arch build); export templates 4.7.2 installed in `~/.local/share/godot/export_templates/4.7.2.stable/` (checksum verified); Sui CLI 1.84.0 with a testnet config; Node 22.
- **PC (Windows 11, PowerShell):** Godot 4.7.2 official; 27/27 pass; Node 24, Python 3.13.
- **Test wallets:** testnet-only. A CLI address funded from the faucet, and a separate testnet test address imported into Slush. No keys or recovery phrases in chat, Claude Code or files.

## 6. Lessons

- The first `sui client` command with no config starts interactive setup and creates a key. Answer the prompt; don't Ctrl+C it.
- Give one command per block when a command may prompt.
- Browser extension popups close when you click outside them; finish the flow inside the popup.
- Spike scripts use repo-relative paths: run them from the repo root.
- Serve local test pages with `--bind 127.0.0.1`.
- Localhost pages are trusted origins, so they can't test Chrome Private Network Access.

## 7. Open items

1. ❓ **Spike 1b stage 2:** connect page on HTTPS (GitHub Pages, testnet only) calling `127.0.0.1`. Needs the user's OK to publish.
2. ❓ **Spike 3:** zkLogin with a self-hosted prover (Docker `mysten/zklogin` prover + prover-fe, Groth16 zkey; memory needs 🔍), OAuth client (Google) set up by the user, salt handling.
3. ❓ **Spike 2:** Android round trip (Slush app link / Custom Tabs, return to game). Needs Android export setup and a phone.
4. ❓ Windows click-through of spikes 1a and 1b.
5. ❓ CONTRIBUTING, code of conduct.
6. ❓ Minimum supported Godot version.
7. ❓ Architecture spec v0.1 and API design v0.1 (after the spikes).
8. ❓ mattinfra reply.
9. 🟡 M1: add `typescript` as a dev dependency and type-check the JS.
10. 🟡 M1: `run/main_scene` moves from the spike to a demo scene.
11. 🔍 Spike 1a: digest and whether the Slush popup was ever blocked (not recorded).
12. 🔍 Grant payment currency, application requirements, Sui brand rules for "Sui" in the name.
13. ❓ Gas sponsor sustainability (STRATEGY session).
14. ❓ Donation address and README "Support" section.
15. ❓ GitHub org handle (renamed to `ddeok-machine`; final choice open).

## 8. Next

1. Stage 2 (HTTPS, PNA).
2. Spike 3 (zkLogin, self-hosted prover).
3. Spike 2 (Android).
4. Then the spec and API design, and the M0 gate.
