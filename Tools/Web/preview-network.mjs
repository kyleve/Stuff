import { execFileSync } from 'node:child_process';
import { once } from 'node:events';
import { existsSync } from 'node:fs';
import { get } from 'node:http';
import { createServer, isIPv4 } from 'node:net';
import { networkInterfaces } from 'node:os';

const macApp = '/Applications/Tailscale.app/Contents/MacOS/Tailscale';

function status() {
    const cli = process.platform === 'darwin' && existsSync(macApp) ? macApp : 'tailscale';
    try {
        return JSON.parse(execFileSync(cli, ['status', '--json', '--peers=false'], {
            // The macOS app may open its GUI when launched without a terminal.
            env: { ...process.env, TAILSCALE_BE_CLI: '1' },
            timeout: 2000, killSignal: 'SIGKILL', stdio: ['ignore', 'pipe', 'ignore'],
        }));
    } catch {
        return null;
    }
}

// A VPN interface or a shared address alone doesn't identify this machine's tailnet.
export function previewNetwork(state = status(), readInterfaces = networkInterfaces) {
    let interfaces;
    try {
        interfaces = readInterfaces();
    } catch {
        return { addresses: [], tailnet: null };
    }
    const addresses = [];
    let tailnet = null;
    for (const [name, entries] of Object.entries(interfaces)) {
        for (const { address, family, internal } of entries ?? []) {
            if (internal || family !== 'IPv4' || !isIPv4(address)) continue;
            addresses.push([name, address]);
            const [first, second] = address.split('.').map(Number);
            if (first === 100 && second >= 64 && second < 128 &&
                state?.BackendState === 'Running' && Array.isArray(state.TailscaleIPs) &&
                state.TailscaleIPs.includes(address)) {
                tailnet = address;
            }
        }
    }
    return { addresses, tailnet };
}

if (import.meta.main) console.log(JSON.stringify(previewNetwork()));

async function checkRoute(host, port, path) {
    const request = get({
        host, port, path, agent: false, signal: globalThis.AbortSignal.timeout(10000),
        headers: { 'X-Stuff-Probe': '1' },
    });
    const [response] = await once(request, 'response');
    response.destroy();
    if (response.statusCode < 200 || response.statusCode >= 300 ||
        response.headers['x-stuff-preview'] !== String(process.pid)) {
        throw new Error(`Unexpected response on port ${port} (HTTP ${response.statusCode})`);
    }
}

async function reportRoute(host, port, path, label) {
    try {
        await checkRoute(host, port, path);
        const name = label === 'Local' ? 'localhost' : host;
        console.log(`${label}: http://${name}:${port}${path}`);
    } catch (error) {
        console.warn(`${label} listener started but the route check failed.`, error.message);
    }
}

// Keep both listeners in Astro's process. Passing the socket to the same HTTP
// server preserves WebSocket upgrades for live reload, without a persistent proxy.
export async function sharePreview(server, path, { tailnet } = previewNetwork()) {
    const { port, address } = server.address();
    const lan = address === '0.0.0.0';
    server.prependListener('request', (request, response) => {
        if (!request.headers['x-stuff-probe']) return;
        response.setHeader('X-Stuff-Preview', String(process.pid));
        if (lan) response.setHeader('X-Stuff-LAN', '1');
    });
    // The background manager probes its selected route on start and status.
    if (path) await reportRoute(lan ? '127.0.0.1' : address, port, path, 'Local');
    if (!tailnet) {
        console.log('Tailscale unavailable. Skipping tailnet preview.');
        return;
    }
    if (!server.listening) return;
    if (!lan) {
        try {
            const listener = createServer(socket => server.emit('connection', socket));
            server.once('close', () => listener.close());
            listener.listen(port, tailnet);
            await once(listener, 'listening');
        } catch (error) {
            console.warn('Could not start the Tailscale listener.', error.code ?? error.message);
            return;
        }
    }
    if (path) await reportRoute(tailnet, port, path, 'Tailscale');
}
