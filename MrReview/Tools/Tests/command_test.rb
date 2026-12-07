# frozen_string_literal: true

require 'base64'
require 'digest'
require 'fileutils'
require 'json'
require 'open3'
require 'openssl'
require 'socket'
require 'timeout'
require 'tmpdir'

# Exercise the real listener, pinned certificate, private control channel,
# SwiftData reopen and OS signal path. No user registration is opened.
class CommandTest
  ROOT = File.expand_path('../../..', __dir__)
  COMMAND = File.join(ROOT, 'MrReview/Tools/.build/debug/mr-review')
  WRAPPER = File.join(ROOT, 'mr-review')
  PLAN = '2026-01-01-first'
  OTHER = '2026-01-02-second'

  def check(ok, message)
    raise message unless ok
  end

  def initialize(directory)
    @checkout = File.join(directory, 'data checkout é')
    @logs = []
    alias_path = File.join(directory, 'alias')
    File.symlink(directory, alias_path)
    @env = { 'MR_REVIEW_HOME' => File.join(alias_path, 'private') }
    @port = TCPServer.open('127.0.0.1', 0) { |socket| socket.addr[1] }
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

  def command(*args, success: true)
    output, error, status = Open3.capture3(@env, COMMAND, @checkout, *args)
    check(status.success? == success, "Unexpected #{args.first} status #{status.exitstatus}: #{error}")
    output.strip
  end

  def start
    @log = File.join(File.dirname(@checkout), "service-#{@logs.length}.log")
    @logs << @log
    @pid = Process.spawn(@env, COMMAND, @checkout, 'serve', '--port', @port.to_s, out: @log, err: [:child, :out])
    Timeout.timeout(30) do
      until File.read(@log).include?('is ready')
        if Process.waitpid(@pid, Process::WNOHANG)
          @pid = nil
          raise "Service exited: #{File.read(@log)[0, 500]}"
        end
        sleep 0.05
      end
    end
    status = command('status')
    check(status.start_with?('ready'), 'Readiness was published too early')
    @build = status[/build (\S+)/, 1]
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

  def request(path, status: 200, host: "127.0.0.1:#{@port}", token: @token, build: @build, headers: [], upgrade: false)
    connection = socket
    fields = ["GET #{path} HTTP/1.1", "Host: #{host}", "X-Mr-Review-Build: #{build}", *headers]
    fields << "Authorization: Bearer #{token}" if token
    if upgrade
      key = Base64.strict_encode64(OpenSSL::Random.random_bytes(16))
      fields.concat(['Connection: Upgrade', 'Upgrade: websocket', "Sec-WebSocket-Key: #{key}", 'Sec-WebSocket-Version: 13'])
    else
      fields << 'Connection: close'
    end
    connection.write(fields.join("\r\n") + "\r\n\r\n")
    line = connection.gets
    check(line&.split&.at(1).to_i == status, "#{path.split('?').first} expected #{status}, got #{line.inspect}")
    response_headers = {}
    while (field = connection.gets) && field != "\r\n"
      name, value = field.split(':', 2)
      response_headers[name.downcase] = value.strip
    end
    return connection if status == 101
    return connection.close if upgrade

    body = connection.read(Integer(response_headers.fetch('content-length')))
    connection.close
    response_headers['content-type'] == 'image/png' ? body : JSON.parse(body)
  end

  def hint(connection)
    header = Timeout.timeout(40) { connection.read(2) }
    check(header&.bytes == [129, 7] && connection.read(7) == 'refresh', 'Expected a content-free change hint')
  end

  def native_transport(pair)
    # Keep SwiftPM's standalone host graph independent of app-only targets.
    # Compile the real URLSession client with the exact same wire package.
    package = File.join(File.dirname(@checkout), 'NativeTransport')
    sources = File.join(package, 'Sources', 'Probe')
    FileUtils.mkdir_p(sources)
    File.symlink(File.join(ROOT, 'MrReview', 'API'), File.join(package, 'API'))
    %w[Pairing.swift Transport.swift].each do |name|
      FileUtils.cp(File.join(ROOT, 'MrReview', 'MrReviewCore', 'Sources', name), sources)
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
      binary = File.join(package, '.build', 'debug', 'Probe')
      _, failure, result = Open3.capture3(binary, @draft, stdin_data: JSON.generate(pair))
      check(result.success?, failure)
    ensure
      File.binwrite(@draft, original)
    end
  end

  def run
    help, _, status = Open3.capture3({ 'PATH' => '/usr/bin:/bin' }, WRAPPER, '--help', chdir: @checkout)
    check(status.success? && help.include?('serve'), 'Early help failed')
    first_home = @env.fetch('MR_REVIEW_HOME')
    @env['MR_REVIEW_HOME'] = "#{first_home}-port-test"
    command('pair', success: false)
    TCPServer.open('127.0.0.1', @port) do |occupied|
      command('serve', '--port', @port.to_s, success: false)
      check(!occupied.closed?, 'Port conflict disturbed another listener')
      command('link', "Plans/#{PLAN}/README.md", success: false)
    end
    @env['MR_REVIEW_HOME'] = first_home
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
      check(ipc.read.include?('Build mismatch'), 'Forwarded build mismatch accepted')
    end
    command('serve', success: false)
    command('reset', '--confirm', success: false)
    pair = JSON.parse(command('pair', '--plan', PLAN))
    @pin, @token = pair.values_at('fingerprint', 'token')
    check(pair.fetch('endpoint') == "https://127.0.0.1:#{@port}", 'Incorrect endpoint')
    native_transport(pair)
    inventory = JSON.parse(command('list'))
    check(inventory.length == 2, 'Expected two plans')
    first, other = inventory
    read = JSON.parse(command('read', PLAN))
    check(read.dig('inputs', 'README.md') == Digest::SHA256.file(@draft).hexdigest, 'Input inventory mismatch')
    link = command('link', "Plans/#{PLAN}/README.md", '--section', 'decision')
    check(link.start_with?("mrreview://plan/#{first['id']}/") && !link.include?(@token), 'Bad destination')
    command('link', "Plans/#{PLAN}/README.md", '--section', 'missing', success: false)
    request('/api/sync', status: 401, token: nil)
    request('/api/sync', status: 403, host: 'example.test')
    request('/api/sync', status: 403, headers: ['Origin: https://example.test'])
    request('/api/sync', status: 426, build: 'wrong')
    request('/api/events', status: 400, build: 'wrong', upgrade: true)
    request('/api/events', status: 400, token: nil, upgrade: true)
    sync = request('/api/sync')
    check(sync['reset'] && sync['reviews'] == [first], 'Grant leaked a plan')
    request("/api/reviews/#{other['id']}?digest=#{other['digest']}", status: 403)
    path = "/api/reviews/#{first['id']}"
    query = "?digest=#{first['digest']}"
    content = request(path + query)
    check(content == read['content'], 'API and command disagree')
    figure = content.fetch('assets').first.fetch('id')
    asset = "#{path}/assets/#{figure}#{query}"
    request(asset, status: 401, token: nil)
    check(request(asset).start_with?("\x89PNG".b), 'Diagram was not rendered')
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
    a.close
    stop('INT')
    b.close
    check(command('status').start_with?('stopped'), 'Stopped registration unreadable')
    start
    check(request("/api/sync?since=#{delta['cursor']}")['reviews'] == [], 'Restart lost cursor')
    stream = request('/api/events', status: 101, upgrade: true)
    hint(stream)
    command('revoke', JSON.parse(command('grants')).first.fetch('id'))
    request('/api/sync', status: 401)
    frame = Timeout.timeout(5) { stream.read(2) }
    check(frame.nil? || frame.getbyte(0) == 136, 'Revoked stream remained open')
    stream.close
    narrow = JSON.parse(command('pair', '--plan', PLAN)).fetch('token')
    broad = JSON.parse(command('pair')).fetch('token')
    old = request('/api/sync', token: narrow)
    # Simulate power loss. The old socket can remain, but the kernel lock
    # and durable checkpoint must allow exactly one replacement owner.
    Process.kill('KILL', @pid)
    Process.wait(@pid)
    @pid = nil
    stamp = File.join(home, 'registration', 'build')
    original_build = File.binread(stamp)
    File.write(stamp, 'other-build')
    command('status', success: false)
    command('reset', success: false)
    File.binwrite(stamp, original_build)
    start
    check(request('/api/sync', token: narrow) == old, 'Interrupted owner lost durable authorization')
    stream = request('/api/events', status: 101, upgrade: true, token: narrow)
    hint(stream)
    added = File.join(@checkout, 'Plans', '2026-01-03-unpublished')
    FileUtils.mkdir_p(added)
    long_title = 'Other private work ' * 500
    File.write(File.join(added, 'README.md'), "# #{long_title}\n")
    published = request('/api/sync', token: broad)['reviews']
    check(published.length == 3, 'New plan missed')
    preview = published.find { |review| review['series'] == File.basename(added) }
    check(preview['title'].bytesize <= 2048 && preview['title'].end_with?('…'), 'Unbounded inventory title')
    full = request("/api/reviews/#{preview['id']}?digest=#{preview['digest']}", token: broad)
    check(full.dig('pages', 0, 'title') == long_title.strip, 'Preview truncated the document')
    check(request('/api/sync', token: narrow) == old, 'Hidden edit advanced the restricted cursor')
    check(IO.select([stream], nil, nil, 0.2).nil?, 'Hidden edit generated a restricted hint')
    stream.close
    directory = File.dirname(@draft)
    File.rename(directory, File.join(@checkout, 'retired'))
    FileUtils.mkdir_p(directory)
    File.write(@draft, "# Revised\n")
    removed = request("/api/sync?since=#{old['cursor']}", token: narrow)
    check(removed['removed'] == [first['id']] && removed['reviews'].empty?, 'Replacement inherited grant')
    check(request('/api/sync', token: broad)['reviews'].none? { |r| r['id'] == first['id'] }, 'Replacement reused ID')
    request(path + query, status: 404, token: broad)
    stop
    command('reset', success: false)
    check(JSON.parse(command('read', PLAN)).dig('content', 'pages', 0, 'title') == 'Revised', 'Stopped read failed')
    @logs.each do |log|
      check([@token, PLAN, 'Private fixture', @checkout].none? { |value| File.read(log).include?(value) }, 'Private log output')
    end
    command('reset', '--confirm')
    check(File.read(@draft) == "# Revised\n", 'Reset damaged the checkout')
    start
    replacement = JSON.parse(command('pair'))
    check(replacement['fingerprint'] != @pin, 'Reset reused identity')
    @pin = replacement['fingerprint']
    request('/api/sync', status: 401)
    check(request('/api/sync', token: replacement['token'])['reviews'].none? { |r| r['id'] == first['id'] }, 'Reused retired link')
    check(!File.exist?(@marker), 'Untrusted checkout executable ran')
    puts 'Mr Review command and transport checks passed.'
  ensure
    stop
  end
end

Timeout.timeout(300) { Dir.mktmpdir { |directory| CommandTest.new(directory).run } }
