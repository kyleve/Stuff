# frozen_string_literal: true

require 'base64'
require 'digest'
require 'fileutils'
require 'json'
require 'zlib'
require 'open3'
require 'openssl'
require 'securerandom'
require 'socket'
require 'timeout'
require 'tmpdir'
require_relative '../../../../../Tools/repository'

# Exercise the real listener, pinned certificate, private control channel,
# SwiftData reopen and OS signal path. No user registration is opened.
class CommandTest
  ROOT = Repository.root(__FILE__)
  COMMAND = File.join(ROOT, 'Apple/Apps/MrReview/Tools/.build/debug/mr-review')
  WRAPPER = File.join(ROOT, 'mr-review')
  PLAN = '2026-01-01-first'
  OTHER = '2026-01-02-second'

  def check(ok, message)
    raise message unless ok
  end

  def initialize(directory)
    @checkout = File.join(directory, 'data checkout é')
    @logs = []
    @generations = {}
    alias_path = File.join(directory, 'alias')
    File.symlink(directory, alias_path)
    @env = { 'MR_REVIEW_HOME' => File.join(alias_path, 'private') }
    @port = TCPServer.open('127.0.0.1', 0) { |socket| socket.addr[1] }
    # Keep these tests offline, including when the service handles the
    # forwarded command using its own executable search path.
    bin = File.join(directory, 'bin')
    FileUtils.mkdir_p(bin)
    github = File.join(bin, 'gh')
    File.write(github, <<~'SH')
      #!/bin/sh
      [ "$1 $2 $3 $4" = "api --hostname github.com graphql" ] || exit 1
      echo '{"data":{"viewer":{"id":"user1","login":"reviewer"},"repository":{"id":"repo1","nameWithOwner":"Example/Reader"}}}'
    SH
    File.chmod(0o755, github)
    @env['PATH'] = "#{bin}:#{ENV.fetch('PATH')}"
    @marker = File.join(directory, 'executed')
    @draft = File.join(@checkout, 'Plans', PLAN, 'README.md')
    other = File.join(@checkout, 'Plans', OTHER, 'README.md')
    [@draft, other].each { |path| FileUtils.mkdir_p(File.dirname(path)) }
    system('/usr/bin/git', 'init', '-q', @checkout, exception: true)
    script = File.join(@checkout, 'mr-review')
    File.write(script, "#!/bin/sh\ntouch '#{@marker}'\n")
    File.chmod(0o755, script)
    %w[core.fsmonitor diff.decoy.command filter.decoy.clean filter.decoy.smudge].each do |key|
      system('/usr/bin/git', '-C', @checkout, 'config', key, "'#{script}'", exception: true)
    end
    File.write(File.join(@checkout, '.gitattributes'), "*.md diff=decoy filter=decoy\n")
    system([script, script], exception: true)
    check(File.exist?(@marker), 'Decoy control failed')
    File.delete(@marker)
    File.write(@draft, "# Private fixture\n\n## Decision\n\n```mermaid\nflowchart LR\n  A --> B\n```\n")
    File.write(other, "# Restricted fixture\n")
  end

  def command(*args, success: true, input: "", wrapper: false)
    executable = wrapper ? [WRAPPER, '--checkout', @checkout] : [COMMAND, @checkout]
    output, error, status = Open3.capture3(@env, *executable, *args, stdin_data: input, chdir: @checkout)
    check(status.success? == success, "Unexpected #{args.first} status #{status.exitstatus}: #{error}")
    output.strip
  end

  def launch_until_ready(*options)
    @log = File.join(File.dirname(@checkout), "service-#{@logs.length}.log")
    @logs << @log
    @pid = Process.spawn(@env, COMMAND, @checkout, 'serve', '--port', @port.to_s, *options, out: @log, err: [:child, :out])
    Timeout.timeout(30) do
      until File.read(@log).include?('is ready')
        if Process.waitpid(@pid, Process::WNOHANG)
          @pid = nil
          raise "Service exited: #{File.read(@log)[0, 500]}"
        end
        sleep 0.05
      end
    end
  end

  def start(*options)
    launch_until_ready(*options)
    status = command('status')
    check(status.start_with?('ready'), 'Readiness was published too early')
    @build = status[/API (\S+)/, 1]
  end

  def stop(signal = 'TERM')
    return unless @pid

    Process.kill(signal, @pid)
    _, status = Timeout.timeout(15) { Process.wait2(@pid) }
    @pid = nil
    check(status.success?, "Unclean shutdown #{status}")
  rescue Timeout::Error
    Process.kill('KILL', @pid)
    Process.wait(@pid)
    @pid = nil
    raise
  end

  def socket
    tcp = TCPSocket.new('127.0.0.1', @port)
    ssl = OpenSSL::SSL::SSLSocket.new(tcp)
    ssl.sync_close = true
    ssl.connect
    check(Digest::SHA256.hexdigest(ssl.peer_cert.to_der) == @pin, 'Unexpected service identity')
    ssl
  end

  def generation_headers(token)
    value = @generations[token]
    return [] unless value

    ["X-Mr-Review-Service: #{value.fetch('service')}", "X-Mr-Review-Device: #{value.fetch('device')}",
     'X-Mr-Review-App: 1.0 (4)', 'X-Mr-Review-Platform: mac']
  end

  def request(path, status: 200, host: "127.0.0.1:#{@port}", token: @token, build: @build, headers: [], capture: nil, upgrade: false, post: nil, proxy: false, revoked: false)
    connection = proxy ? UNIXSocket.open(@proxy) : socket
    method = post ? 'POST' : 'GET'
    data = post ? JSON.generate(post) : ''
    fields = ["#{method} #{path} HTTP/1.1", "Host: #{host}", "X-Mr-Review-Build: #{build}", *headers]
    fields.concat(['Content-Type: application/json', "Content-Length: #{data.bytesize}"]) if post
    fields << "Authorization: Bearer #{token}" if token
    fields.concat(generation_headers(token)) unless path == '/api/generation'
    if upgrade
      key = Base64.strict_encode64(OpenSSL::Random.random_bytes(16))
      fields.concat(['Connection: Upgrade', 'Upgrade: websocket', "Sec-WebSocket-Key: #{key}", 'Sec-WebSocket-Version: 13'])
    else
      fields << 'Connection: close'
    end
    connection.write(fields.join("\r\n") + "\r\n\r\n")
    connection.write(data) if post
    line = connection.gets
    actual = line&.split&.at(1).to_i
    check(Array(status).include?(actual), "#{path.split('?').first} expected #{status}, got #{line.inspect}")
    response_headers = {}
    while (field = connection.gets) && field != "\r\n"
      name, value = field.split(':', 2)
      response_headers[name.downcase] = value.strip
    end
    return connection if actual == 101
    return connection.close if upgrade || actual == 404
    check(response_headers['x-mr-review-build'] == @build, 'Response lacks matching build')
    check(response_headers['x-mr-review-revoked'] == (revoked ? '1' : nil), 'Ambiguous device revocation')

    capture&.merge!(response_headers)
    return connection.close if actual == 304
    body = connection.read(Integer(response_headers.fetch('content-length')))
    connection.close
    body = Zlib.gunzip(body) if response_headers['content-encoding'] == 'gzip'
    result = response_headers['content-type'] == 'image/png' ? body : JSON.parse(body)
    @generations[result.fetch('token')] = result.fetch('generation') if path == '/api/pair' && actual == 200
    result
  end

  def offer(*options, wrapper: false)
    value = JSON.parse(command('pair', *options, wrapper: wrapper))
    check(value.keys.sort == %w[address code] && value['code'].match?(/\A[0-9]{6}\z/), 'Unexpected pairing output')
    if value['address'].start_with?('https://127.0.0.1:')
      endpoint, @pin = value.fetch('address').split('#')
      check(endpoint == "https://127.0.0.1:#{@port}" && @pin.match?(/\A[0-9a-f]{64}\z/), 'Incorrect local endpoint')
    end
    value
  end

  def pair(name, wrapper: false)
    code = offer('--local', wrapper: wrapper).fetch('code')
    request('/api/pair', token: nil, post: { code: code, deviceName: name }).fetch('token')
  end

  def hint(connection)
    header = Timeout.timeout(40) { connection.read(2) }
    check(header&.bytes == [129, 7] && connection.read(7) == 'refresh', 'Expected a content-free change hint')
  end

  def prepare(name)
    request = File.join(File.dirname(@checkout), "#{name}.json")
    plan = JSON.parse(command('prepare', "Plans/#{PLAN}", '--out', request, wrapper: name == 'initial'))
    check(File.stat(request).mode & 0o077 == 0, 'Request is not private')
    check(plan == JSON.parse(File.read(request)), 'Prepared request differs from review')
    request
  end

  def record(request, explanation: 'README.md shows the decision.', success: true, wrapper: false)
    output = command('record', "Plans/#{PLAN}", '--request', request, '--author', 'Reviewer',
                     '--name', 'Decision', input: explanation, success: success, wrapper: wrapper)
    JSON.parse(output) if success
  end

  def named(path, other, sync, first, figure)
    check(request("#{path}/history").empty?, 'Legacy plan has invented history')
    check(request("/api/reviews/#{other['id']}/history").empty?, "Sibling history unavailable")
    command('prepare', "Plans/#{PLAN}", '--out', File.join(@checkout, 'unsafe.json'), success: false)
    prepared = prepare('initial')
    @stale_parent = prepare('same-parent')
    @revision = record(prepared, wrapper: true)
    record(@stale_parent, success: false)
    record(prepared, explanation: 'README.md changed for another reason.', success: false)
    @retry = prepared
    history = request("#{path}/history")
    check(history == [@revision], 'Installed revision disagrees with history')
    check(history.first['id'] == JSON.parse(File.read(prepared))['id'], 'Lost request identity')
    check(JSON.parse(command('check', "Plans/#{PLAN}")) == history, 'Validation disagrees with API')
    source = command('source', "Plans/#{PLAN}/README.md", '--revision', @revision['id'])
    check(File.binread(File.join(@checkout, source)) == File.binread(@draft), 'Captured source differs')
    changed = request("/api/sync?since=#{sync['cursor']}")
    check(changed.dig('reviews', 0, 'historyDigest') && changed.dig('reviews', 0, 'digest') == first['digest'],
          'New history with unchanged draft was missed')
    history_digest = changed.dig('reviews', 0, 'historyDigest')
    request("#{path}/history?digest=stale", status: 409)
    request("#{path}/history?after=#{@revision['id']}", status: 400)
    remaining = request("#{path}/history?digest=#{history_digest}&after=#{@revision['id']}")
    check(remaining.empty?, 'Unexpected continuation')
    request("#{path}?revision=&digest=#{first['digest']}", status: 400)
    request("#{path}?revision=unknown&digest=#{first['digest']}", status: 404)
    request("#{path}?revision=#{@revision['id']}&digest=wrong", status: 409)
    @historical = "?revision=#{@revision['id']}&digest=#{first['digest']}"
    @historical_asset = "#{path}/assets/#{figure}#{@historical}"
    @drifting = prepare('drifting')
  end

  def native_transport
    # Keep SwiftPM's standalone host graph independent of app-only targets.
    # Compile the real URLSession client with the exact same wire package.
    package = File.join(File.dirname(@checkout), 'NativeTransport')
    sources = File.join(package, 'Sources', 'Probe')
    FileUtils.mkdir_p(sources)
    File.symlink(File.join(ROOT, 'Apple', 'Apps', 'MrReview', 'API'), File.join(package, 'API'))
    %w[Pairing.swift Transport.swift].each do |name|
      FileUtils.cp(File.join(ROOT, 'Apple', 'Apps', 'MrReview', 'MrReviewCore', 'Sources', name), sources)
    end
    FileUtils.cp(File.join(__dir__, 'LiveTransport.swift'), sources)
    File.write(File.join(package, 'Package.swift'), <<~SWIFT)
      // swift-tools-version: 6.2
      import PackageDescription
      let package = Package(
          name: "NativeTransport", platforms: [.macOS(.v26)],
          dependencies: [.package(path: "API")],
          targets: [.executableTarget(name: "Probe", dependencies: [.product(name: "MrReviewAPI", package: "API")])]
      )
    SWIFT
    system('swift', 'build', '--package-path', package, exception: true)
    original = File.binread(@draft)
    begin
      @probe = File.join(package, '.build', 'debug', 'Probe')
      _, failure, result = Open3.capture3(@probe, @draft, stdin_data: JSON.generate(offer))
      check(result.success?, failure)
    ensure
      File.binwrite(@draft, original)
    end
  end

  def damage_and_repair(path, second)
    first_id = @revision.fetch('id')
    page = "Plans/#{PLAN}/README.md"
    intact = command('link', page, '--revision', first_id)
    old = request('/api/sync')
    later = File.join(@checkout, command('source', page, '--revision', second.fetch('id')))
    original = File.binread(later)
    begin
      File.binwrite(later, 'corrupted later input')
      command('check', "Plans/#{PLAN}", success: false)
      command('link', page, '--revision', second['id'], success: false)
      check(command('link', page, '--revision', first_id) == intact, 'Intact destination lost')
      source = command('source', page, '--revision', first_id)
      check(File.binread(File.join(@checkout, source)).include?('mermaid'), 'Lost immutable fallback')
      delta = request("/api/sync?since=#{old['cursor']}")
      partial = delta.fetch('reviews').first
      check(partial['historyIssue'] && partial['historyDigest'], 'Missing partial history warning or digest')
      check(request("#{path}/history?digest=#{partial['historyDigest']}") == [@revision], 'Unverified capture advertised')
      request("#{path}/history?digest=#{old.dig('reviews', 0, 'historyDigest')}", status: 409)
      _, failure, status = Open3.capture3(@probe, intact, stdin_data: JSON.generate(offer))
      check(status.success?, failure)
    ensure
      File.binwrite(later, original)
    end
    repaired = request("/api/sync?since=#{delta['cursor']}")
    check(repaired['reviews'] == [old['reviews'].first], 'Repair did not restore complete history')
  end

  def sibling_links(left, right)
    [[left, right], [right, left]].each do |from, target|
      link = command('link', "Plans/#{PLAN}/README.md", '--revision', target, '--from', from)
      check(link.include?("revision=#{target}") && link.include?("from=#{from}"), 'Lost explicit sibling comparison')
    end
  end

  def reconcile(path, second)
    # Simulate merging two separately recorded successors of the first entry.
    versions = File.join(File.dirname(@draft), 'review', 'versions')
    saved = Dir.glob(File.join(versions, "#{second['id']}-*")).fetch(0)
    parked = File.join(File.dirname(@checkout), 'parked')
    File.rename(saved, parked)
    data = File.join(File.dirname(@draft), 'evidence.json')
    File.write(data, '{"value":1}')
    File.write(@draft, "# Alternate\n\n## Review inputs\n\n- [Measurements](evidence.json)\n")
    third = record(prepare('sibling'), explanation: 'README.md links evidence.json to explain the alternate decision.')
    File.rename(parked, saved)
    command('check', "Plans/#{PLAN}", success: false)
    sibling_links(second['id'], third['id'])
    File.write(@draft, "# Revised\n")
    request_file = File.join(File.dirname(@checkout), 'reconcile.json')
    command('prepare', "Plans/#{PLAN}", '--out', request_file, '--reconcile')
    order = [@revision['id'], second['id'], third['id']]
    merge = JSON.parse(command('record', "Plans/#{PLAN}", '--request', request_file, '--author', 'Reviewer',
                               '--name', 'Reconciled', '--order', order.join(','), '--base', second['id'],
                               input: 'README.md keeps the revised decision and removes the alternate evidence.json.'))
    check(merge['order'] == order + [merge['id']], 'Wrong reconciliation order')
    evidence = merge.fetch('changes').find { |change| change['path'] == 'evidence.json' }
    check(evidence['parent'] == third['id'] && evidence['before'] == Digest::SHA256.file(data).hexdigest && !evidence['after'],
          'History omitted a removed supplemental input or attributed it to the wrong parent')
    check(request("#{path}/history") == [@revision, second, third, merge], 'Reconciled history mismatch')
    sibling_links(second['id'], third['id'])
  end

  def run
    help, _, status = Open3.capture3({ 'PATH' => '/usr/bin:/bin' }, WRAPPER, '--help', chdir: @checkout)
    check(status.success? && help.include?('serve') && help.include?('repository enable'), 'Early help failed')
    first_home = @env.fetch('MR_REVIEW_HOME')
    @env['MR_REVIEW_HOME'] = "#{first_home}-port-test"
    command('pair', success: false)
    TCPServer.open('127.0.0.1', @port) do |occupied|
      command('serve', '--port', @port.to_s, success: false)
      check(!occupied.closed?, 'Port conflict disturbed another listener')
      command('link', "Plans/#{PLAN}/README.md", success: false)
    end
    @env['MR_REVIEW_HOME'] = first_home
    # Stop as soon as readiness is announced, before a status round trip.
    launch_until_ready
    stop
    start
    result, error, status = Open3.capture3(@env, WRAPPER, '--checkout', @checkout, 'list', chdir: @checkout)
    check(status.success? && JSON.parse(result).length == 2, "Trusted wrapper failed: #{error}")
    home = Dir.glob(File.join(File.realpath(@env['MR_REVIEW_HOME']), '*')).first
    sockets = [home, home.delete_prefix('/private')].map do |path|
      "/private/tmp/mr-review-#{Process.uid}-#{Digest::SHA256.hexdigest(path)[0, 32]}/control"
    end
    UNIXSocket.open(sockets.find { |path| File.socket?(path) }) do |ipc|
      ipc.write(JSON.generate(build: 'wrong', command: { status: {} }))
      ipc.close_write
      check(ipc.read.include?('API mismatch'), 'Forwarded build mismatch accepted')
    end
    command('serve', success: false)
    command('reset', '--confirm', success: false)
    command('pair', '--plan', PLAN, success: false)
    command('pair', '--write', wrapper: true, success: false)
    @token = pair('Mac')
    inventory = JSON.parse(command('list'))
    check(inventory.length == 2, 'Expected two plans')
    first, other = inventory
    repo = 'Example/Reader'
    source = JSON.parse(command('repository', 'enable', repo, wrapper: true))
    check(source['name'] == repo && source['account'] == 'reviewer', 'Repository identity mismatch')
    status = JSON.parse(command('admin', 'status'))
    check(!status.key?('tailscaleAddress') && status.fetch('repositories').map { |entry| entry.fetch('name') } == [repo],
          'Admin did not report enabled sources on the loopback service')
    command('repository', 'enable', 'Example/../Reader', success: false)
    association = [repo, "Plans/#{PLAN}"]
    lookup = JSON.parse(command('plan', 'lookup', *association))
    check(lookup['registered'] == false, 'Standalone discovery implicitly bound a plan')
    bound = JSON.parse(command('plan', 'register', *association))
    check(bound['registration'] == first['id'], 'The PR used a different standalone conversation')
    check(bound['link'] == command('link', "Plans/#{PLAN}/README.md"), 'The registered link is incorrect')
    read = JSON.parse(command('read', PLAN))
    check(read.dig('inputs', 'README.md') == Digest::SHA256.file(@draft).hexdigest, 'Input inventory mismatch')
    link = command('link', "Plans/#{PLAN}/README.md", '--section', 'decision')
    check(link.start_with?("mrreview://plan/#{first['id']}/") && !link.include?(@token), 'Bad destination')
    command('link', "Plans/#{PLAN}/README.md", '--section', 'missing', success: false)
    request('/api/pulls/Example/Reader/1/current', status: 401, token: nil)
    request('/api/pulls', status: 401, token: nil, post: { sources: {} })
    request('/api/pulls', status: 426, build: 'wrong', post: { sources: {} })
    check(request('/api/pulls', post: { sources: {} }) == [source], 'Paired sources differ from the mini')
    request('/api/sync', status: 401, token: nil)
    request('/api/sync', status: 403, host: 'example.test')
    request('/api/sync', status: 403, headers: ['Origin: https://example.test'])
    request('/api/sync', status: 426, build: 'wrong')
    request('/api/events', status: 400, build: 'wrong', upgrade: true)
    request('/api/events', status: 400, token: nil, upgrade: true)
    sync = request('/api/sync')
    check(request('/api/sync?refresh=0') == sync, 'Indexed inventory disagreed with a completed scan')
    request('/api/sync?refresh=0&refresh=0', status: 400)
    request('/api/sync?refresh=yes', status: 400)
    check(sync['reset'] && sync['reviews'].map { |r| r['id'] } == inventory.map { |r| r['id'] }, 'Missing owner plan')
    request("/api/reviews/#{other['id']}?digest=#{other['digest']}")
    path = "/api/reviews/#{first['id']}"
    query = "?digest=#{first['digest']}"
    headers = {}
    content = request(path + query, headers: ['Accept-Encoding: gzip'], capture: headers)
    check(headers['cache-control'] == 'private, no-cache', 'Private validation required')
    check(headers['content-encoding'] == 'gzip', 'Expected compressed content')
    conditional = ["If-None-Match: #{headers.fetch('etag')}"]
    request(path + query, headers: conditional, status: 304)
    request(path + query, headers: conditional, token: nil, status: 401)
    request(path + query, headers: conditional, build: 'wrong', status: 426)
    identity = {}
    check(request(path + query, headers: ['Accept-Encoding: gzip;q=0'], capture: identity) == content, 'Representation changed')
    check(!identity.key?('content-encoding') && identity['etag'] == headers['etag'], 'Identity negotiation failed')
    check(request('/api/repositories') == [source], 'GET lost repository access')
    check(request('/api/changes').keys.sort == %w[inbox plans progress pulls rules], 'Invalid versions')
    check(content == read['content'], 'API and command disagree')
    figure = content.fetch('assets').first.fetch('id')
    asset = "#{path}/assets/#{figure}#{query}"
    request(asset, status: 401, token: nil)
    check(request(asset).start_with?("\x89PNG".b), 'Diagram was not rendered')
    named(path, other, sync, first, figure)
    native_transport
    request('/api/sync')
    a = request('/api/events', status: 101, upgrade: true)
    b = request('/api/events', status: 101, upgrade: true)
    hint(a)
    hint(b)
    File.write(@draft, "# Revised\n")
    hint(a)
    hint(b)
    delta = request("/api/sync?since=#{sync['cursor']}")
    check(!delta['reset'] && delta.dig('reviews', 0, 'id') == first['id'], 'Lost continuity')
    request(path + query, status: 409)
    request(asset, status: 409)
    check(request(path + @historical) == content, 'Historical read fell through to draft')
    check(content.dig('assets', 0, 'source').include?('flowchart'), 'Captured diagram lacks source')
    check(request(@historical_asset).start_with?("\x89PNG".b), 'Lost captured figure')
    a.close
    stop('INT')
    b.close
    check(command('status').start_with?('stopped'), 'Stopped registration unreadable')
    check(JSON.parse(command('repository', 'list')) == [source], 'Restart lost the repository')
    archived = JSON.parse(command('plan', 'lookup', *association, '--revision', @revision['id']))
    check(archived['link'] == command('link', "Plans/#{PLAN}/README.md", '--revision', @revision['id']),
          'The stopped CLI failed to verify the named plan')
    command('plan', 'retire', *association)
    command('repository', 'retire', repo)
    check(JSON.parse(command('repository', 'list')).empty?, 'Retirement lost across restart')
    record(@drifting, success: false)
    second = record(prepare('second'), explanation: 'README.md retires the diagram.')
    check(record(@retry) == @revision, 'Retry after later changes lost its original receipt')
    link = command('link', "Plans/#{PLAN}/README.md", '--revision', second['id'], '--from', @revision['id'])
    check(link.include?("revision=#{second['id']}") && link.include?("from=#{@revision['id']}"), 'Invalid comparison link')
    start
    check(request('/api/pulls', post: { listings: {} }).empty?, 'Retired repository remains visible')
    catchup = request("/api/sync?since=#{delta['cursor']}")
    check(!catchup['reset'] && catchup['reviews'].length == 1, 'Restart missed stopped capture')
    check(request("#{path}/history") == [@revision, second], 'Timeline changed after restart')
    damage_and_repair(path, second)
    reconcile(path, second)
    stream = request('/api/events', status: 101, upgrade: true)
    hint(stream)
    command('revoke', JSON.parse(command('devices')).first.fetch('id'))
    request('/api/changes', status: 401, revoked: true, headers: ['If-None-Match: *'])
    request('/api/sync', status: 401, revoked: true)
    frame = Timeout.timeout(5) { stream.read(2) }
    check(frame.nil? || frame.getbyte(0) == 136, 'Revoked stream remained open')
    stream.close
    sibling = pair('Mac')
    old = request('/api/sync', token: sibling)
    abandoned = offer
    # Simulate power loss. The old socket can remain, but the kernel lock
    # and durable checkpoint must allow exactly one replacement owner.
    Process.kill('KILL', @pid)
    Process.wait(@pid)
    @pid = nil
    stamp = File.join(home, 'registration', 'build')
    original_build = File.binread(stamp)
    File.write(stamp, 'other-build')
    command('status', success: false)
    command('reset', '--confirm', success: false)
    command('upgrade-api', '--from', original_build, '--confirm', success: false)
    check(File.binread(stamp) == 'other-build', 'Mismatched API changed the stamp')
    ['other-build', 'mr-review-0011', 'mr-review-9999'].each do |incompatible|
      File.write(stamp, incompatible)
      command('upgrade-api', '--from', incompatible, '--confirm', success: false)
      check(File.binread(stamp) == incompatible, 'Unknown, legacy or newer API was overwritten')
    end
    # 0013 is the first reusable registration. This also tests a retry after
    # the stamp was written but the release command missed the acknowledgement.
    File.write(stamp, 'mr-review-0013')
    command('upgrade-api', '--from', 'mr-review-0013', '--confirm', wrapper: true)
    check(File.binread(stamp) == original_build, 'Explicit API upgrade failed')
    start
    request('/api/sync', status: 401, revoked: true)
    request('/api/pair', token: nil, post: { code: abandoned['code'], deviceName: 'Mac' }, status: 401)
    check(request('/api/sync', token: sibling) == old, 'Interrupted owner lost durable authorization')
    stream = request('/api/events', status: 101, upgrade: true, token: sibling)
    hint(stream)
    new_series = '2026-01-03-unpublished'
    overview = File.join(@checkout, 'Plans', new_series, 'README.md')
    FileUtils.mkdir_p(File.dirname(overview))
    long_title = 'Other private work ' * 500
    File.write(overview, "# #{long_title}\n")
    published = request('/api/sync', token: sibling)['reviews']
    check(published.length == 3, 'New plan missed')
    preview = published.find { |review| review['series'] == new_series }
    check(preview['title'].bytesize <= 2048 && preview['title'].end_with?('…'), 'Unbounded inventory title')
    full = request("/api/reviews/#{preview['id']}?digest=#{preview['digest']}", token: sibling)
    check(full.dig('pages', 0, 'title') == long_title.strip, 'Preview truncated the document')
    hint(stream)
    stream.close
    directory = File.dirname(@draft)
    File.rename(directory, File.join(@checkout, 'retired'))
    FileUtils.mkdir_p(directory)
    File.write(@draft, "# Revised\n")
    removed = request("/api/sync?since=#{old['cursor']}", token: sibling)
    check(removed['removed'] == [first['id']] && removed['reviews'].length == 2, 'Missing replacement and new plan')
    check(request('/api/sync', token: sibling)['reviews'].none? { |r| r['id'] == first['id'] }, 'Replacement reused ID')
    request(path + query, status: 404, token: sibling)
    stop
    command('reset', success: false)
    check(JSON.parse(command('read', PLAN)).dig('content', 'pages', 0, 'title') == 'Revised', 'Stopped read failed')
    @logs.each do |log|
      check([@token, PLAN, 'Private fixture', @checkout].none? { |value| File.read(log).include?(value) }, 'Private log output')
    end
    pause = JSON.parse(command('maintenance', 'pause', "Plans/#{PLAN}")).fetch('pauseID')
    old_generation = @generations.fetch(sibling)
    old_reviews = JSON.parse(command('list'))
    command('reset', '--confirm')
    check(File.read(@draft) == "# Revised\n", 'Reset damaged the checkout')
    start
    replacement = sibling
    capture = {}
    request('/api/sync', token: sibling, status: 409, capture: capture)
    check(capture['x-mr-review-reset'] == '1', 'Reset lacked a generation warning')
    request('/api/events', token: sibling, upgrade: true, status: 400)
    request('/api/sync', status: 401, token: @token, revoked: true)
    current = request('/api/generation', token: sibling, post: { device: old_generation['device'] })
    check(current['device'] == old_generation['device'] && current['service'] != old_generation['service'], 'Wrong store replaced')
    @generations[sibling] = current
    restored = request('/api/sync', token: sibling)['reviews']
    check(restored.map { |r| r['id'] } == old_reviews.map { |r| r['id'] }, 'Reset changed registration IDs')
    check(restored.none? { |r| r['id'] == first['id'] }, 'Reused retired link')
    paused = JSON.parse(command('maintenance', 'status', "Plans/#{PLAN}"))
    check(paused['paused'] && paused['pauseID'] == pause, 'Reset silently resumed a partial repair')
    listing = request('/api/sync', token: replacement).fetch('reviews').find { |row| row['series'] == PLAN }
    check(listing['issue'].include?('Paused'), 'The paused plan looked available')
    request("/api/reviews/#{listing['id']}/discussion", status: 503, token: replacement)
    command('read', PLAN, success: false)
    command('discussion', 'list', "Plans/#{PLAN}", success: false)
    command('maintenance', 'resume', "Plans/#{PLAN}", '--pause', SecureRandom.uuid, success: false)
    command('maintenance', 'resume', "Plans/#{PLAN}", '--pause', pause)
    check(JSON.parse(command('read', PLAN)).dig('content', 'pages', 0, 'title') == 'Revised', 'Resume failed')
    check(!File.exist?(@marker), 'Untrusted checkout executable ran')
    stop
    puts 'Mr Review command and transport checks passed.'
  ensure
    stop
  end
end

require_relative 'discussion_transport'
require_relative 'serve_transport'

Timeout.timeout(90) { Dir.mktmpdir { |directory| ServeTransport.new(directory).run } }

Timeout.timeout(180) { Dir.mktmpdir { |directory| DiscussionTransport.new(directory).run } }
Timeout.timeout(300) { Dir.mktmpdir { |directory| CommandTest.new(directory).run } }
