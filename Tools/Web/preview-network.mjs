import { execFileSync } from 'node:child_process';
import { once } from 'node:events';
import { existsSync } from 'node:fs';
import { get } from 'node:http';
import { get as getHTTPS } from 'node:https';
import { createServer, isIPv4 } from 'node:net';
import { networkInterfaces } from 'node:os';

const macApp = '/Applications/Tailscale.app/Contents/MacOS/Tailscale';

function tailscale(...command) {
    const cli = process.platform === 'darwin' && existsSync(macApp) ? macApp : 'tailscale';
    try {
        return JSON.parse(execFileSync(cli, [...command, '--json'], {
            // The macOS app may open its GUI when launched without a terminal.
            env: { ...process.env, TAILSCALE_BE_CLI: '1' },
            timeout: 2000, killSignal: 'SIGKILL', stdio: ['ignore', 'pipe', 'ignore'],
        }));
    } catch {
        return null;
    }
}

function record(value) {
    return value !== null && typeof value === 'object' && !Array.isArray(value);
}

function privateConfigs(config) {
    if (!record(config) || !record(config.Foreground ?? {})) return [];
    const configs = [config, ...Object.values(config.Foreground ?? {})];
    // Vite accepts hostnames across ports. A public Funnel on another port
    // could share that permission, including a temporary foreground route.
    for (const current of configs) {
        if (!record(current)) return [];
        const { AllowFunnel: funnel = {} } = current;
        if (!record(funnel) || Object.values(funnel).some(open => open !== false)) return [];
    }
    return configs;
}

// Serve preserves the original Host header. Allow this machine's name only
// for a dedicated private HTTPS listener pointing at this exact Astro port.
function privateServe(port, state, readServe) {
    const dns = state.Self?.DNSName;
    if (!port || typeof dns !== 'string') return null;
    const host = dns.replace(/\.$/, '');
    if (!/^(?:[a-z0-9-]+\.)+ts\.net$/.test(host) ||
        !Array.isArray(state.CertDomains) || !state.CertDomains.includes(host)) return null;
    const target = 'http://127.0.0.1:' + port;
    for (const config of privateConfigs(readServe())) {
        for (const [key, listener] of Object.entries(config.TCP ?? {})) {
            if (listener?.HTTPS !== true || !/^[1-9]\d{0,4}$/.test(key) || Number(key) > 65535) continue;
            const handlers = config.Web?.[host + ':' + key]?.Handlers;
            const proxy = handlers?.['/']?.Proxy;
            if ((proxy === target || proxy === target + '/') && Object.keys(handlers).length === 1) {
                return { host, port: Number(key), targetPort: port };
            }
        }
    }
    return null;
}

// A VPN interface or a shared address alone doesn't identify this machine's tailnet.
export function previewNetwork(port, {
    state = tailscale('status', '--peers=false'),
    readInterfaces = networkInterfaces,
    readServe = () => tailscale('serve', 'status'),
} = {}) {
    let interfaces;
    try {
        interfaces = readInterfaces();
    } catch {
        return { addresses: [], tailnet: null, serve: null };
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
    return { addresses, tailnet, serve: tailnet ? privateServe(port, state, readServe) : null };
}

export function previewHosts(port, discover = previewNetwork) {
    const { serve } = discover(port);
    return serve ? [serve.host] : [];
}

// Vite builds its host checks before listening. Re-evaluate permissions on
// each Astro configuration, independently of the later link check.
export function previewIntegration(file, discover = previewNetwork) {
    return {
        name: 'stuff-preview',
        hooks: {
            'astro:config:setup': ({ addWatchFile, config, updateConfig }) => {
                addWatchFile(file);
                updateConfig({ server: { allowedHosts: previewHosts(config.server.port, discover) } });
            },
            'astro:server:setup': ({ server }) => {
                const http = server.httpServer;
                http?.once('listening', () => {
                    void sharePreview(http, process.env.STUFF_PREVIEW_PATH, discover);
                });
            },
        },
    };
}

async function checkRoute({ host, port, path, pid, timeout = 10000 }, requestURL = get) {
    const request = requestURL({
        host, port, path, agent: false, rejectUnauthorized: true, signal: globalThis.AbortSignal.timeout(timeout),
        headers: { 'X-Stuff-Probe': '1' },
    });
    const [response] = await once(request, 'response');
    response.destroy();
    if (response.statusCode < 200 || response.statusCode >= 300 ||
        response.headers['x-stuff-preview'] !== String(pid)) {
        throw new Error(`Unexpected response on port ${port} (HTTP ${response.statusCode})`);
    }
}

// A port can change at startup, and a route can change while Astro runs.
// Recheck the requested path through TLS before handing out the link.
export async function verifiedServeURL({ serve }, { port, pid, path }, requestURL = getHTTPS) {
    if (!serve || serve.targetPort !== port) return null;
    try {
        await checkRoute({ host: serve.host, port: serve.port, path, pid, timeout: 2000 }, requestURL);
        return 'https://' + serve.host + (serve.port === 443 ? '' : ':' + serve.port) + path;
    } catch {
        return null;
    }
}

async function reportRoute(host, port, path, label) {
    try {
        await checkRoute({ host, port, path, pid: process.pid });
        const name = label === 'Local' ? 'localhost' : host;
        console.log(`${label}: http://${name}:${port}${path}`);
    } catch (error) {
        console.warn(`${label} listener started but the route check failed.`, error.message);
    }
}

// Keep both listeners in Astro's process. Passing the socket to the same HTTP
// server preserves WebSocket upgrades for live reload, without a persistent proxy.
export async function sharePreview(server, path, discover = previewNetwork) {
    const { port, address } = server.address();
    const lan = address === '0.0.0.0';
    server.prependListener('request', (request, response) => {
        if (!request.headers['x-stuff-probe']) return;
        response.setHeader('X-Stuff-Preview', String(process.pid));
        if (lan) response.setHeader('X-Stuff-LAN', '1');
    });
    // The background manager probes its selected route on start and status.
    if (path) await reportRoute(lan ? '127.0.0.1' : address, port, path, 'Local');
    if (!server.listening) return;
    // Astro can change ports or restart Vite without reloading its config.
    // Discover the listeners at handoff, after checking the actual server.
    const network = discover(path ? port : undefined);
    const { tailnet } = network;
    if (!tailnet) {
        console.log('Tailscale unavailable. Skipping tailnet preview.');
        return;
    }
    let listening = lan;
    if (!lan) {
        try {
            const listener = createServer(socket => server.emit('connection', socket));
            server.once('close', () => listener.close());
            listener.listen(port, tailnet);
            await once(listener, 'listening');
            listening = true;
        } catch (error) {
            console.warn('Could not start the Tailscale listener.', error.code ?? error.message);
        }
    }
    if (!path) return;
    const https = await verifiedServeURL(network, { port, pid: process.pid, path });
    if (https) console.log('Tailscale: ' + https);
    else if (listening) await reportRoute(tailnet, port, path, 'Tailscale');
}

if (import.meta.main) {
    const [port, pid, path] = process.argv.slice(2);
    const server = { port: Number(port), pid: Number(pid), path };
    const network = previewNetwork(server.port);
    const https = await verifiedServeURL(network, server);
    console.log(JSON.stringify({ addresses: network.addresses, tailnet: network.tailnet, https }));
}
