Throwaway proof-of-concept code. Never shipped, never imported by `addons/`.

## Spike 1b stage 2: HTTPS connect page

An HTTPS page on a public origin hands a signed digest to the game on `127.0.0.1`. Stage 2 checks that this works
when the page is not on localhost, and how each browser gates the request from a public page to loopback. Test in
Brave, Chromium and Firefox; Chrome is not a target. Testnet only, never real funds.

### Local build and run

PowerShell:

```powershell
.\spikes\desktop_handoff\build.ps1
```

fish:

```fish
fish spikes/desktop_handoff/build.fish
```

The server blocks its terminal. Serve the staged page in a first terminal (the game's default page is
`http://localhost:8061/connect.html`):

```powershell
cd build\connect
python -m http.server 8061 --bind 127.0.0.1
```

fish equivalent:

```fish
cd build/connect; python3 -m http.server 8061 --bind 127.0.0.1
```

Then run the game from the repo root in a second terminal:

```powershell
& "<godot 4.7.2 console executable>" --path . res://spikes/desktop_handoff/desktop_handoff.tscn
```

### Publishing the test page (manual only)

The workflow is `.github/workflows/pages.yml`. It has only a `workflow_dispatch` trigger, so nothing is published
unless someone starts it. A `workflow_dispatch` workflow must exist on the default branch before it can be started
([GitHub docs](https://docs.github.com/en/actions/how-tos/manage-workflow-runs/manually-run-a-workflow)).
`gh workflow run <workflow> --ref <branch>` can start it on another branch.

1. In the repo settings, enable Pages with source "GitHub Actions".
2. In the Actions tab, run the "Publish connect page" workflow.
3. The job summary lists the size and sha256 of the 3 published files. Compare them with your local build if needed.
4. The page is at `https://<owner>.github.io/<repo>/spikes/connect/connect.html`.

The `github-pages` environment may restrict which branches can deploy. If the deploy job is refused, check the
environment's branch rules in the repo settings.

### Launching the game against the hosted page

PowerShell:

```powershell
& "<godot 4.7.2 console executable>" --path . res://spikes/desktop_handoff/desktop_handoff.tscn -- --connect-url=https://<owner>.github.io/<repo>/spikes/connect/connect.html
```

fish:

```fish
"<godot 4.7.2 console executable>" --path . res://spikes/desktop_handoff/desktop_handoff.tscn -- --connect-url=https://<owner>.github.io/<repo>/spikes/connect/connect.html
```

Only `https://` URLs, `http://localhost:<port>` and `http://127.0.0.1:<port>` are accepted. A rejected URL falls
back to the default localhost page (the rejected value is not echoed in the log).

### Browser notes

| Browser | Note | Status |
| --- | --- | --- |
| Chromium | Local Network Access: a public page that requests loopback or the local network gets a permission prompt. The blog says the prompt launches in Chrome 142. | Prompt launching in Chrome 142: verified (blog update note). The permission name `loopback-network`: verified (read in Chrome's current guidance page and MDN). Behaviour in our flow: unverified, to be tested. |
| Brave | A "localhost" permission: sites cannot reach localhost resources by default. The permission prompt appears only for sites on Brave's trusted list. Others stay blocked without a prompt. | Verified (read in docs). Whether our test page is affected, and how to allow it in site settings: unverified, to be tested. |
| Firefox | Local network permission controls are being rolled out. | Unverified: the page could not be read (a bot challenge blocked it). Check the page and the behaviour in the browser. Mozilla's support page was reported with different rollout versions (a gradual rollout starting with Firefox 151, and an earlier note that Enhanced Tracking Protection "Strict" users got it from 149), so the behaviour depends on the version; record the version in the matrix. |

Links:

- Chromium: https://developer.chrome.com/blog/local-network-access
- Chromium: https://developer.chrome.com/docs/modern-web-guidance/guides/security/local-network-access
- Chromium: https://developer.mozilla.org/en-US/docs/Web/HTTP/Reference/Headers/Permissions-Policy/loopback-network
- Brave: https://brave.com/privacy-updates/27-localhost-permission/
- Firefox: https://support.mozilla.org/en-US/kb/control-personal-device-local-network-permissions-firefox

Slush in Firefox: there is no trusted Slush extension known to us, so use the Slush web app in Firefox. Do not install
look-alike "Slush" extensions from the add-on store.

### Results matrix (template)

Fill one row per run. Leave a cell empty if it does not apply, and write `n.a.` where the column says so.
"Delivery line" is the status text the page shows after it tries the game. "Received via" and "rejected request" are
the game log lines. Note CSP errors in the console column.

| Browser | Scenario | Date | OS | Browser version | Slush mode (extension / web app) | Permission state on the page | Prompt shown (yes/no/n.a.) | Delivery line on the page | Game "received via" line | Game "rejected request" line | Verified (yes/no) | Console errors | Notes |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Brave | First visit | | | | | | | | | | | | |
| Brave | Prompt, then Allow | | | | | | | | | | | | |
| Brave | Prompt, then Block | | | | | | | | | | | | |
| Brave | Already allowed in site settings | | | | | | | | | | | | |
| Brave | Already blocked in site settings | | | | | | | | | | | | |
| Brave | Manual "Return to the game" link | | | | | | | | | | | | |
| Chromium | First visit | | | | | | | | | | | | |
| Chromium | Prompt, then Allow | | | | | | | | | | | | |
| Chromium | Prompt, then Block | | | | | | | | | | | | |
| Chromium | Already allowed in site settings | | | | | | | | | | | | |
| Chromium | Already blocked in site settings | | | | | | | | | | | | |
| Chromium | Manual "Return to the game" link | | | | | | | | | | | | |
| Firefox | First visit | | | | | | | | | | | | |
| Firefox | Prompt, then Allow | | | | | | | | | | | | |
| Firefox | Prompt, then Block | | | | | | | | | | | | |
| Firefox | Already allowed in site settings | | | | | | | | | | | | |
| Firefox | Already blocked in site settings | | | | | | | | | | | | |
| Firefox | Manual "Return to the game" link | | | | | | | | | | | | |

### Wrong-origin check

While the game is waiting for the callback, send a request with the wrong `Origin`. The port is in the game log
("listening on 127.0.0.1:<port>").

PowerShell (use `curl.exe`, not the `curl` alias):

```powershell
curl.exe -i -X POST -H "Origin: https://other.example" -H "Content-Type: application/json" --data "{}" http://127.0.0.1:<port>/cb
```

fish:

```fish
curl -i -X POST -H "Origin: https://other.example" -H "Content-Type: application/json" --data "{}" http://127.0.0.1:<port>/cb
```

Expected: `HTTP/1.1 403 Forbidden`, and a `rejected request: bad origin (origin https://other.example)` line in the game
log. The game keeps waiting afterwards.

### Known limitations

- The CSP has not been verified with the Slush web-app popup.
- The state and port travel in the page's query string, so the page host's logs can see them. A URL fragment would
  avoid that; deferred.
- The shared `github.io` origin is shared by all pages of the account.
- The game accepts any digest whose on-chain status is SUCCESS. Before M2 it must also check sender, recipient and amount.
- Browser history may keep the original URL, including the state.
- Non-ASCII and unusual hosts are not normalised the way a browser would.
- `build.fish` was not run on Linux at the time of writing.

### Stage 2 gate

Stage 2 passes when all of these hold:

- Chromium: the "Prompt, then Allow" row is verified via POST. Brave: the "Already allowed in site settings" row is
  verified via POST (Brave may never show a prompt).
- The Block rows are either verified via GET, or the fallback is documented.
- The wrong-origin check shows 403 and the `rejected request` log line.
- Every result is recorded in the next project log.
