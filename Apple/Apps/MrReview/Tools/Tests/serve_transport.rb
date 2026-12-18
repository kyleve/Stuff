# frozen_string_literal: true

# Exercise Serve's actual backend contract without publishing a route, creating
# a certificate or changing the developer's tailnet. The local client connects
# directly to the same Unix HTTP socket that accepts the Serve proxy.
class ServeTransport < CommandTest
  HOST = 'mini.example.ts.net'
  ROUTING = ["X-Forwarded-Host: #{HOST}", 'X-Forwarded-Proto: https'].freeze

  def remote(path, host: 'localhost', headers: ROUTING, **options)
    request(path, host: host, headers: headers, proxy: true, **options)
  end

  def run
    # CI can override TMPDIR with a shared path that production correctly refuses.
    private_tmp = IO.popen(['/usr/bin/getconf', 'DARWIN_USER_TEMP_DIR'], &:read).strip
    Dir.mktmpdir('mr', private_tmp) do |directory|
      @proxy = File.join(File.realpath(directory), 'http')
      options = ['--tailscale', HOST, '--socket', @proxy]
      command('admin', 'status', success: false)
      check(!File.exist?(@env.fetch('MR_REVIEW_HOME')), 'Admin poll created a registration')
      reject_unsafe_paths(options)
      @env['MR_REVIEW_LEGACY_VOLUME'] = '11223344-1234-1234-1234-112233445566:12345'
      start(*options)
      @env.delete('MR_REVIEW_LEGACY_VOLUME')
      check(File.socket?(@proxy) && command('status').include?(HOST), 'Missing Serve backend')
      status = JSON.parse(command('admin', 'status'))
      check(status.fetch('ready') && status.fetch('processID') == @pid && status.fetch('api') == @build &&
            status.fetch('port') == @port && status.fetch('tailscaleAddress') == HOST &&
            status.fetch('reconciledAt') && status.fetch('planCount') == 2 && status.fetch('repositories').empty?,
            'Admin did not observe the active owner')
      command('admin', 'list', success: false)
      command('admin', 'pair', '--plan', PLAN, success: false)
      local = offer('--local')
      remote('/api/pair', token: nil, post: { code: local['code'], deviceName: 'Mac' }, status: 401)
      @token = request('/api/pair', token: nil, post: { code: local['code'], deviceName: 'Mac' }).fetch('token')
      pending = JSON.parse(command('admin', 'pair'))
      check(pending.fetch('address') == HOST, 'Wrong default pairing address')
      body = { code: pending.fetch('code'), deviceName: 'Mac' }
      request('/api/pair', token: nil, post: body, status: 401)
      remote('/api/pair', token: nil, post: body, build: 'wrong', status: 426)
      remote('/api/pair', token: nil, post: body, headers: ROUTING + ['Tailscale-Funnel-Request: ?1'], status: 403)
      remote('/api/pair', token: nil, post: body, headers: ROUTING + ['Origin: https://example.test'], status: 403)
      remote('/api/pair?extra=1', token: nil, post: body, status: 400)
      remote('/api/pair', token: nil, post: body.merge(extra: 'x' * 1024), status: 400)
      results = Array.new(2) do
        Thread.new { remote('/api/pair', token: nil, post: body, status: [200, 401]) }
      end.map(&:value)
      tokens = results.filter_map { |result| result['token'] }
      check(tokens.length == 1 && tokens.first != @token, 'Concurrent exchanges did not issue exactly one fresh token')
      remote('/api/pair', token: nil, post: body, status: 401)
      devices = JSON.parse(command('admin', 'devices'))
      check(devices.map { |device| device['deviceName'] } == %w[Mac Mac] && devices.map { |d| d['id'] }.uniq.size == 2,
            'Duplicate names confused independent devices')
      remote_token = tokens.first
      check(!devices.to_s.include?(remote_token), 'Device listing leaked a credential')
      check_routing(remote_token)
      # Recover the same private socket after an interrupted shutdown.
      Process.kill('KILL', @pid)
      Process.wait(@pid)
      @pid = nil
      start(*options)
      stream = remote('/api/events', token: remote_token, status: 101, upgrade: true)
      hint(stream)
      review = remote('/api/sync', token: remote_token).fetch('reviews').first
      path = "/api/reviews/#{review.fetch('id')}/drafts"
      draft = { 'draftID' => SecureRandom.uuid, 'versionID' => SecureRandom.uuid, 'payload' => Base64.strict_encode64('remote') }
      remote(path, token: remote_token, post: { save: { _0: draft } })
      check(request(path) == [draft], 'Remote write missed the local owner')
      hint(stream)
      check(remote('/api/sync', token: remote_token) == request('/api/sync'), 'Owner devices diverged')
      revoked = JSON.parse(command('admin', 'revoke', devices.last.fetch('id')))
      check(revoked == { 'revoked' => true }, 'Missing admin revocation receipt')
      remote('/api/sync', token: remote_token, status: 401, revoked: true)
      remote('/api/sync', token: SecureRandom.hex(32), status: 401)
      remote('/api/events', token: remote_token, upgrade: true, status: 400)
      frame = Timeout.timeout(5) { stream.read(2) }
      check(frame.nil? || frame.getbyte(0) == 136, 'Revoked remote subscription remained open')
      stream.close
      request('/api/sync')
      stop
      # The CLI intentionally supports offline reads and revocation. The app
      # must never acquire the store lock or act without a running owner.
      id = devices.first.fetch('id')
      command('admin', 'status', success: false)
      command('admin', 'devices', success: false)
      command('admin', 'revoke', id, success: false)
      check(JSON.parse(command('devices')).map { |device| device['id'] } == [id], 'Admin acted offline')
      check(!File.exist?(@proxy), 'Serve socket survived graceful shutdown')
      @logs.each do |log|
        check([@token, remote_token, pending['code']].none? { |secret| File.read(log).include?(secret) }, 'Secret logged')
      end
    ensure
      stop
    end
    puts 'Mr Review owner pairing and Serve backend checks passed.'
  end

  def check_routing(token)
    remote('/api/sync', token: nil, headers: ROUTING + ['Tailscale-User-Login: owner'], status: 401)
    remote('/api/sync', token: token, host: HOST, status: 403)
    remote('/api/sync', token: token, headers: [], status: 403)
    bad_routes = [
      ["X-Forwarded-Host: wrong.example.ts.net", ROUTING.last],
      [ROUTING.first, 'X-Forwarded-Proto: http'],
      ROUTING + ['Origin: https://example.test'],
      ROUTING + ['Tailscale-Funnel-Request: ?1']
    ]
    bad_routes.each do |headers|
      remote('/api/sync', token: token, headers: headers, status: 403)
      remote('/api/events', token: token, headers: headers, upgrade: true, status: 400)
    end
    remote('/api/events', token: nil, upgrade: true, status: 400)
    remote('/api/events', token: token, build: 'wrong', upgrade: true, status: 400)
    remote('/api/devices', token: token, status: 404)
    remote('/api/admin/status', token: token, status: 404)
    remote('/api/revoke', token: token, post: {}, status: 404)
    request('/api/sync', headers: ROUTING, status: 403)
  end

  def reject_unsafe_paths(options)
    args = ['serve', '--port', @port.to_s]
    command(*args, '--tailscale', HOST, success: false)
    command(*args, '--socket', @proxy, success: false)
    command(*args, '--tailscale', 'example.test', '--socket', @proxy, success: false)
    File.write(@proxy, 'keep')
    command(*args, *options, success: false)
    check(File.read(@proxy) == 'keep', 'Ordinary file replaced by socket')
    File.delete(@proxy)
    UNIXServer.open(@proxy) do
      command(*args, *options, success: false)
      UNIXSocket.open(@proxy, &:close)
    end
    File.delete(@proxy)
    File.symlink('.', @proxy)
    command(*args, *options.take(3), File.join(@proxy, 'nested'), success: false)
    File.unlink(@proxy)
    File.chmod(0o755, File.dirname(@proxy))
    command(*args, *options, success: false)
    File.chmod(0o700, File.dirname(@proxy))
  end
end
