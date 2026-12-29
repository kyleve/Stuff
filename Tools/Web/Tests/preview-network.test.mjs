import assert from 'node:assert/strict';
import { once } from 'node:events';
import { createServer, get } from 'node:http';
import { test } from 'node:test';
import { previewNetwork, sharePreview } from '../preview-network.mjs';

test('require a running Tailscale address on a local IPv4 interface', () => {
    const ip = '100.64.0.5';
    const interfaces = {
        lo: [{ family: 'IPv4', internal: true, address: '127.0.0.1' }],
        en0: [{ family: 'IPv4', address: '192.0.2.2' }],
        utun1: [{ family: 'IPv6', address: 'fe80::1' }, { family: 'IPv4', address: ip }],
    };
    const running = { BackendState: 'Running', TailscaleIPs: ['fe80::1', ip] };
    assert.deepEqual(previewNetwork(running, () => interfaces), {
        addresses: [['en0', '192.0.2.2'], ['utun1', ip]], tailnet: ip,
    });
    assert.deepEqual(previewNetwork(running, () => { throw new Error('Interface lookup failed'); }),
        { addresses: [], tailnet: null });
    for (const state of [null, {}, { ...running, BackendState: 'Stopped' },
        { ...running, TailscaleIPs: ip }, { ...running, TailscaleIPs: ['100.64.0.6'] },
        { ...running, TailscaleIPs: ['192.0.2.2'] }]) {
        assert.equal(previewNetwork(state, () => interfaces).tailnet, null);
    }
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
    await sharePreview(server, '/apps/', { tailnet: null });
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
    await sharePreview(server, '/demo/', { tailnet: '127.0.0.1' });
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
    await sharePreview(server, '/', { tailnet: '127.0.0.1' });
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
    await sharePreview(server, '/missing', { tailnet: '127.0.0.1' });
    assert.equal(log.mock.callCount(), 0);
    assert.match(warn.mock.calls.at(-1).arguments[0], /Tailscale listener started/);
    const response = await globalThis.fetch('http://127.0.0.1:' + server.address().port + '/fixed');
    assert.equal(await response.text(), '/fixed');
});
