// Spike 1b: connect page. Opened by a native Godot build; the wallet signs a testnet self-transfer
// and the result goes back to the game over 127.0.0.1. Testnet only.
import { connectWallet, errMsg, listWalletNames, transferToSelf } from './wallet';

const MAX_AMOUNT_MIST = 100_000_000n; // spike safety cap: 0.1 SUI
const FETCH_TIMEOUT_MS = 60_000; // long enough for the user to answer a permission prompt

type LoopbackPermission = 'granted' | 'denied' | 'prompt' | 'unsupported';

const $ = (id: string): HTMLElement => document.getElementById(id) as HTMLElement;
const say = (id: string, text: string): void => {
  $(id).textContent = text;
};

const params = new URLSearchParams(window.location.search);
const action = params.get('action');
const network = params.get('network');
const state = params.get('state') ?? '';
const portStr = params.get('port') ?? '';
const amountStr = params.get('amount_mist') ?? '';

function validate(): { port: number; amount: bigint } | string {
  if (action !== 'transfer') return 'unsupported action';
  if (network !== 'testnet') return 'testnet only';
  if (!/^\d{1,5}$/.test(portStr) || Number(portStr) < 1024 || Number(portStr) > 65535) return 'bad port';
  if (!/^[0-9a-f]{16,128}$/.test(state)) return 'bad state';
  if (!/^\d{1,18}$/.test(amountStr)) return 'bad amount';
  const amount = BigInt(amountStr);
  if (amount <= 0n || amount > MAX_AMOUNT_MIST) return 'amount out of range';
  return { port: Number(portStr), amount };
}

/** Reads the loopback permission state. Only queries; sends no request and never prompts. */
async function probeLoopbackPermission(): Promise<LoopbackPermission> {
  try {
    // Never query 'local-network-access': it can crash older renderers.
    const status = await navigator.permissions.query({
      name: 'loopback-network',
    } as unknown as PermissionDescriptor);
    return status.state;
  } catch {
    return 'unsupported';
  }
}

async function showLoopbackPermission(): Promise<LoopbackPermission> {
  const permission = await probeLoopbackPermission();
  let text = 'Loopback permission: ' + permission;
  if (permission === 'prompt' || permission === 'unsupported') {
    text +=
      '\nYour browser may ask to let this page connect to the game on this device. ' +
      'Choose Allow. If you block it, the page will redirect instead.';
  }
  say('lna', text);
  return permission;
}

async function returnToGame(port: number, digest: string): Promise<void> {
  const base = `http://127.0.0.1:${port}/cb`;
  const redirectUrl = `${base}?state=${encodeURIComponent(state)}&digest=${encodeURIComponent(digest)}`;

  // Shown before any delivery attempt, so the user can click it if the auto-redirect is blocked.
  const link = $('return-link') as HTMLAnchorElement;
  link.href = redirectUrl;
  link.textContent = 'Return to the game';
  link.hidden = false;

  // Asked again here: the user may have changed the permission since the page loaded.
  if ((await showLoopbackPermission()) === 'denied') {
    say('delivery', 'permission denied; redirecting');
    window.location.href = redirectUrl;
    return;
  }

  const abort = new AbortController();
  const timer = setTimeout(() => abort.abort(), FETCH_TIMEOUT_MS);
  try {
    const res = await fetch(base, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ state, digest }),
      signal: abort.signal,
      targetAddressSpace: 'loopback', // Chromium only; other browsers ignore it
    } as RequestInit & { targetAddressSpace: 'loopback' });
    if (!res.ok) throw new Error('game replied ' + res.status);
    say('delivery', 'fetch POST delivered');
    link.hidden = true; // the game closes its server after one delivery
  } catch (e) {
    const reason = abort.signal.aborted ? 'timed out' : errMsg(e);
    say('delivery', `fetch failed: ${reason}; redirecting`);
    window.location.href = redirectUrl;
  } finally {
    clearTimeout(timer);
  }
}

function main(): void {
  void showLoopbackPermission();
  const v = validate();
  if (typeof v === 'string') {
    say('status', 'Invalid request: ' + v);
    return;
  }
  // The values are in memory now. Drop the query: the Slush library sends window.location.href to the
  // web wallet each time it opens a popup, which would include state and port.
  history.replaceState(null, '', window.location.pathname);
  const reloadNote = document.createElement('p');
  reloadNote.textContent = 'Reloading loses this request. Start again from the game.';
  $('status').after(reloadNote);
  say('status', `Transfer ${v.amount} MIST to yourself on testnet.`);
  const list = $('wallets');
  const names = listWalletNames();
  if (names.length === 0) say('status', 'No Sui wallet found.');
  for (const name of names) {
    const btn = document.createElement('button');
    btn.textContent = 'Connect ' + name;
    btn.onclick = async () => {
      btn.disabled = true;
      try {
        const address = await connectWallet(name);
        say('status', 'Connected: ' + address);
        const send = document.createElement('button');
        send.textContent = 'Sign and send';
        send.onclick = async () => {
          send.disabled = true;
          try {
            const digest = await transferToSelf(v.amount);
            say('digest', 'Digest: ' + digest);
            await returnToGame(v.port, digest);
          } catch (e) {
            say('status', 'Failed: ' + errMsg(e));
            send.disabled = false;
          }
        };
        $('actions').appendChild(send);
      } catch (e) {
        say('status', 'Connect failed: ' + errMsg(e));
        btn.disabled = false;
      }
    };
    list.appendChild(btn);
  }
}

main();
