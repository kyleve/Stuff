import assert from 'node:assert/strict';
import { once } from 'node:events';
import { createServer, get } from 'node:http';
import { test } from 'node:test';
import { previewIntegration, previewNetwork, sharePreview, verifiedServeURL } from '../preview-network.mjs';

test('require a running Tailscale address on a local IPv4 interface', () => {
    const ip = '100.64.0.5';
    const interfaces = {
        lo: [{ family: 'IPv4', internal: true, address: '127.0.0.1' }],
        en0: [{ family: 'IPv4', address: '192.0.2.2' }],
        utun1: [{ family: 'IPv6', address: 'fe80::1' }, { family: 'IPv4', address: ip }],
    };
    const running = { BackendState: 'Running', TailscaleIPs: ['fe80::1', ip] };
    const readInterfaces = () => interfaces;
    assert.deepEqual(previewNetwork(4321, { state: running, readInterfaces }), {
        addresses: [['en0', '192.0.2.2'], ['utun1', ip]], tailnet: ip, serve: null,
    });
    assert.deepEqual(previewNetwork(4321, {
        state: running, readInterfaces() { throw new Error('Interface lookup failed'); },
    }), { addresses: [], tailnet: null, serve: null });
    for (const state of [null, {}, { ...running, BackendState: 'Stopped' },
        { ...running, TailscaleIPs: ip }, { ...running, TailscaleIPs: ['100.64.0.6'] },
        { ...running, TailscaleIPs: ['192.0.2.2'] }]) {
        assert.equal(previewNetwork(4321, { state, readInterfaces }).tailnet, null);
    }
});

test('the Astro config accepts only this machine’s private Serve route for the chosen port', () => {
    const address = '100.64.0.5', host = 'example.test.ts.net';
    const state = {
        BackendState: 'Running', TailscaleIPs: [address], Self: { DNSName: host + '.' }, CertDomains: [host],
    };
    const authority = host + ':9443';
    const route = { Proxy: 'http://127.0.0.1:4397' };
    const config = {
        TCP: { 9443: { HTTPS: true } },
        Web: { [authority]: { Handlers: { '/': route } } },
    };
    let current = config;
    const discover = (port, self = state) => previewNetwork(port, {
        state: self, readInterfaces: () => ({ vpn: [{ family: 'IPv4', address }] }), readServe: () => current,
    });
    const integration = previewIntegration('astro.config.mjs', discover);
    function allowedHosts(port) {
        let hosts;
        integration.hooks['astro:config:setup']({
            config: { server: { port } }, addWatchFile() {},
            updateConfig({ server }) { hosts = server.allowedHosts; },
        });
        return hosts;
    }
    assert.deepEqual(discover(4397).serve, { host, port: 9443, targetPort: 4397 });
    assert.deepEqual(allowedHosts(4397), [host]);
    assert.deepEqual(allowedHosts(4321), []);
    assert.equal(discover(4397, { ...state, BackendState: 'Stopped' }).serve, null);
    assert.equal(discover(4397, { ...state, CertDomains: ['another.test.ts.net'] }).serve, null);
    current = { Foreground: { temporary: config } };
    assert.deepEqual(allowedHosts(4397), [host]);
    for (const invalid of [null, {}, { ...config, TCP: { 9443: { HTTP: true } } },
        { ...config, AllowFunnel: { [authority]: true } },
        { ...config, AllowFunnel: { [host + ':443']: true } },
        { ...config, AllowFunnel: 'unknown' },
        { ...config, Foreground: { temporary: { AllowFunnel: { [host + ':443']: true } } } },
        { ...config, Web: { 'elsewhere.test.ts.net:9443': config.Web[authority] } },
        { ...config, Web: { [authority]: { Handlers: { '/demo/': route } } } },
        { ...config, Web: { [authority]: { Handlers: { '/': route, '/assets/': { Text: 'other service' } } } } },
    ]) {
        current = invalid;
        assert.deepEqual(allowedHosts(4397), []);
    }
});

test('the HTTPS probe requires the selected path, a successful response and the running process', async t => {
    const server = await listen(t, '127.0.0.1');
    const targetPort = server.address().port;
    const serve = { host: 'example.test.ts.net', port: 9443, targetPort };
    const preview = { port: targetPort, path: '/demo/', pid: 34567 };
    let status = 200, pid = preview.pid;
    server.prependListener('request', (request, response) => {
        assert.equal(request.url, '/demo/');
        assert.equal(request.headers['x-stuff-probe'], '1');
        response.statusCode = status;
        response.setHeader('X-Stuff-Preview', String(pid));
    });
    const requests = [];
    const local = options => {
        requests.push([options.host, options.port, options.rejectUnauthorized]);
        return get({ ...options, host: '127.0.0.1', port: targetPort });
    };
    const verify = () => verifiedServeURL({ serve }, preview, local);
    assert.equal(await verify(), 'https://example.test.ts.net:9443/demo/');
    assert.deepEqual(requests, [[serve.host, serve.port, true]]);
    status = 302;
    assert.equal(await verify(), null);
    status = 200;
    pid++;
    assert.equal(await verify(), null);
    preview.port++;
    assert.equal(await verify(), null);
    assert.equal(requests.length, 3);
});

async function listen(t, host, port = 0) {
    const server = createServer((request, response) => response.end(request.url));
    server.listen(port, host);
    await once(server, 'listening');
    t.after(() => server.close());
    return server;
}

test('without Tailscale, print only the checked route on the allocated port', async t => {
    const server = await listen(t, '127.0.0.1');
    const log = t.mock.method(console, 'log', () => {});
    const requests = [];
    server.on('request', request => requests.push(request.url));
    await sharePreview(server, '/apps/', port => {
        assert.equal(port, server.address().port);
        assert.deepEqual(requests, ['/apps/']);
        return { tailnet: null };
    });
    assert.deepEqual(requests, ['/apps/']);
    assert.deepEqual(log.mock.calls.map(call => call.arguments[0]), [
        'Local: http://localhost:' + server.address().port + '/apps/',
        'Tailscale unavailable. Skipping tailnet preview.',
    ]);
});

test('both sockets serve the same route and upgrades, then close together', async t => {
    // Use the two loopback families to exercise real sockets without a VPN.
    const server = await listen(t, '::1');
    const { port } = server.address();
    const url = 'http://127.0.0.1:' + port + '/demo/';
    // A misconfigured HTTPS proxy pointing at a plain HTTP socket fails
    // the handshake. Only the verified direct link should be offered.
    const log = t.mock.method(console, 'log', () => {});
    await sharePreview(server, '/demo/', () => ({
        tailnet: '127.0.0.1', serve: { host: '127.0.0.1', port, targetPort: port },
    }));
    assert.deepEqual(log.mock.calls.map(call => call.arguments[0]), [
        'Local: http://localhost:' + port + '/demo/', 'Tailscale: ' + url,
    ]);
    const response = await globalThis.fetch(url, { headers: { 'X-Stuff-Probe': '1' } });
    assert.equal(response.headers.get('X-Stuff-Preview'), String(process.pid));
    assert.equal(response.headers.get('X-Stuff-LAN'), null);
    assert.equal(await response.text(), '/demo/');
    server.once('upgrade', (request, socket) => {
        socket.end('HTTP/1.1 101 Switching Protocols\r\nConnection: Upgrade\r\nUpgrade: websocket\r\n\r\n');
    });
    const request = get(url, { headers: { Connection: 'Upgrade', Upgrade: 'websocket' } });
    const [, socket] = await once(request, 'upgrade');
    socket.destroy();
    server.close();
    await once(server, 'close');
    await listen(t, '127.0.0.1', port);
});

test('a busy second address leaves the original server and its competitor alone', async t => {
    const server = await listen(t, '::1');
    const { port } = server.address();
    const competitor = await listen(t, '127.0.0.1', port);
    await sharePreview(server, '/', () => ({ tailnet: '127.0.0.1' }));
    assert.ok(server.listening && competitor.listening);
    assert.equal(await (await globalThis.fetch('http://[::1]:' + port + '/local')).text(), '/local');
});

test('a route failure keeps the listener for edits without advertising the broken link', async t => {
    const server = await listen(t, '::1');
    server.prependListener('request', (request, response) => {
        if (request.url === '/missing') response.statusCode = 404;
    });
    const log = t.mock.method(console, 'log', () => {});
    const warn = t.mock.method(console, 'warn', () => {});
    await sharePreview(server, '/missing', () => ({ tailnet: '127.0.0.1' }));
    assert.equal(log.mock.callCount(), 0);
    assert.match(warn.mock.calls.at(-1).arguments[0], /Tailscale listener started/);
    const response = await globalThis.fetch('http://127.0.0.1:' + server.address().port + '/fixed');
    assert.equal(await response.text(), '/fixed');
});
