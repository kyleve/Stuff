# frozen_string_literal: true

# Both paired devices share private drafts and can act as the review owner.
class DiscussionTransport < CommandTest
  def run
    start
    @phone = @token = pair('Phone', wrapper: true)
    @desktop = pair('Mac')
    sync = request('/api/sync')
    @review = sync.fetch('reviews').first
    @series = "Plans/#{PLAN}"
    @path = "/api/reviews/#{@review.fetch('id')}"
    @discussion = "#{@path}/discussion"
    @drafts = "#{@path}/drafts"
    @content = request("#{@path}?digest=#{@review.fetch('digest')}")
    @draft_id = SecureRandom.uuid
    @original = draft('Does this survive a restart?')
    @edited = draft('What about a lost receipt?', @original['versionID'])
    check_access
    original = {}
    refreshed = {}
    request(@discussion, capture: original)
    request(@discussion, headers: ["If-None-Match: #{original.fetch('etag')}"], status: 304, capture: refreshed)
    header = 'x-mr-review-discussion-order'
    before = original.fetch(header).split('.').map(&:to_i)
    after = refreshed.fetch(header).split('.').map(&:to_i)
    check((after <=> before).positive?, 'Unchanged discussion lost its newer capture order')
    share_drafts(sync)
    send_both
    check_agent_access
    switch_branches
    replace_during_upload
    revoke_during_upload
    recover_private_work
    puts 'Mr Review discussion and draft checks passed.'
  ensure
    stop
  end

  def draft(text, parent = nil)
    value = { 'draftID' => @draft_id, 'versionID' => SecureRandom.uuid, 'payload' => Base64.strict_encode64(text) }
    value['parentVersionID'] = parent if parent
    value
  end

  def save(value)
    { save: { _0: value } }
  end

  def check_access
    request("#{@path}/answers", token: nil, status: 401)
    request("#{@path}/clearance", token: nil, status: 401)
    request("#{@path}/batch", token: nil, post: [], status: 401)
    availability = request("#{@path}/answers", token: @phone)
    check(!availability.fetch('available') && availability.fetch('jobs').empty?, 'Unexpected model access')
    immediate = post(@original)
    immediate[:action][:post][:handler] = 'immediate'
    request(@discussion, token: @phone, post: immediate, status: 422)
    request(@drafts, token: nil, status: 401)
    request(@drafts, token: nil, post: save(@original), status: 401)
    request(@discussion, token: nil, post: {}, status: 401)
    request(@discussion, token: @phone, post: {}, status: 400)
    request(@drafts, token: @phone, post: save(@original), build: 'wrong', status: 426)
    request(@drafts, token: @phone, post: save(@original), headers: ['Origin: https://example.test'], status: 403)
    request("#{@discussion}?revision=a&revision=b", status: 400)
    check(request(@drafts, token: @phone).empty?, 'Rejected write leaked into private state')
  end

  def share_drafts(original_sync)
    stream = request('/api/events', status: 101, upgrade: true, token: @desktop)
    hint(stream)
    check(request(@drafts, token: @phone, post: save(@original)) == [@original], 'Private save lost')
    hint(stream)
    stream.close
    check(request(@drafts, token: @desktop) == [@original], 'Desktop missed shared draft')
    check(request('/api/sync', token: @desktop).dig('reviews', 0, 'draftsDigest'), 'Missing digest')
    check(request('/api/sync')['cursor'] != original_sync['cursor'], 'Private draft did not advance the owner cursor')
    check(request(@discussion).fetch('threads').empty?, 'Private draft became public')
    request(@drafts, token: @desktop, post: save(@edited))
    request(@drafts, token: @phone, post: save(@edited.merge('payload' => 'YQ==')), status: 409)
    check(request(@drafts, token: @phone) == [@edited], 'Conflicting save replaced a version')
  end

  def post(value)
    page = @content.fetch('pages').first
    figure = page.fetch('blocks').find { |block| block['kind'] == 'diagram' }
    anchor = { page: page['path'], blockID: figure['id'], digest: @content['digest'],
               spans: [], assetDigest: @content.dig('assets', 0, 'digest') }
    message = { draftID: @draft_id, versionID: value['versionID'], handler: 'batch', anchor: anchor,
                body: Base64.strict_decode64(value['payload']) }
    { id: SecureRandom.uuid, action: { post: message } }
  end

  def send_both
    original = post(@original)
    receipt = request(@discussion, token: @phone, post: original)
    @thread_id = receipt.fetch('recordID')
    # Lose the response, stop without cleanup, and send the other edit first.
    Process.kill('KILL', @pid)
    Process.wait(@pid)
    @pid = nil
    start
    check(request(@drafts, token: @desktop) == [@edited], 'Posting an older copy erased the newer edit')
    second = request(@discussion, token: @desktop, post: post(@edited))
    check(second['recordID'] == @thread_id && second['eventID'] != receipt['eventID'], 'Edit forked the thread')
    retry_receipt = request(@discussion, token: @phone, post: post(@original))
    check(retry_receipt['replayed'] && retry_receipt['eventID'] == receipt['eventID'], 'Lost receipt not recovered')
    changed = post(@original)
    changed[:action][:post][:body] = 'Different content under the same ID'
    request(@discussion, token: @phone, post: changed, status: 409)
    threads = request(@discussion).fetch('threads')
    check(threads.length == 1 && threads.first['events'].length == 2, 'Wrong message count')
    check(request(@drafts, token: @desktop).empty?, 'Sent version stayed private')
    check(request('/api/sync').dig('reviews', 0, 'discussionDigest') != @review['discussionDigest'], 'No thread change')
    File.write(@draft, "# Changed\n")
    check(!request(@discussion).dig('threads', 0, 'placement'), 'Moved comment to unrelated text')
    preview = request("#{@discussion}/evidence/#{@content.dig('assets', 0, 'digest')}")
    check(preview.start_with?("\x89PNG".b), 'Lost original figure')
    link = command('link', "#{@series}/README.md", '--thread', @thread_id)
    check(link.include?("thread=#{@thread_id}"), 'Missing detached destination')
    command('link', "#{@series}/README.md", '--note', @thread_id, success: false)
  end

  def check_agent_access
    request_id = request(@discussion).dig('threads', 0, 'pending', 0, 'id')
    preview = request("#{@path}/batch", token: @phone, post: [request_id])
    check(preview['requestIDs'] == [request_id], 'Batch preview changed selected work')
    stop
    list = JSON.parse(command('discussion', 'list', @series, wrapper: true))
    check(list['seriesIdentity'] == @review['seriesIdentity'], 'Stopped checkout identity changed')
    thread = list.fetch('threads').first
    pending = thread.fetch('pending').first
    viewed = JSON.parse(command('read', PLAN)).dig('content', 'digest')
    answer = { id: SecureRandom.uuid, viewed: { digest: viewed }, action: { reply: {
      threadID: @thread_id, requestID: pending['id'], assignmentID: pending['assignmentID'],
      openingID: pending['openingID'], body: 'The verified event is the receipt.'
    } } }
    args = ['discussion', 'apply', @series, '--agent', 'Fixture agent', '--series-identity']
    command(*args, 'wrong', input: JSON.generate(answer), success: false)
    command(*args, list['seriesIdentity'], input: JSON.generate(answer), success: false)
    batch = ['batch', 'reply', @series, '--request', preview.fetch('id'), '--agent', 'Fixture agent']
    receipt = JSON.parse(command(*batch, input: JSON.generate(answer), wrapper: true))
    check(JSON.parse(command(*batch, input: JSON.generate(answer)))['replayed'], 'Lost batch receipt')
    resolve = { id: SecureRandom.uuid, action: { resolve: { threadID: @thread_id, expected: receipt['eventID'] } } }
    command(*args, list['seriesIdentity'], input: JSON.generate(resolve), success: false)
    guide = { id: SecureRandom.uuid, action: { guide: {
      kind: 'hint', scope: { series: {} }, body: 'Check interruption recovery.'
    } } }
    note = JSON.parse(command('guidance', 'apply', @series, '--agent', 'Fixture agent', input: JSON.generate(guide)))
    local = JSON.parse(command('guidance', 'list', @series))
    check(local.dig('guidance', 0, 'id') == note['recordID'], 'Stopped guidance missing')
    start
    request(@discussion, token: @phone, post: answer.merge(id: SecureRandom.uuid), status: 422)
    check(request(@discussion).dig('threads', 0, 'pending').length == 1, 'Answer consumed independent request')
    check(request('/api/sync').dig('reviews', 0, 'guidanceDigest') == local['digest'], 'Missed stopped guidance')
    link = command('link', "#{@series}/README.md", '--note', note['recordID'])
    check(link.include?("note=#{note['recordID']}"), 'Missing guidance destination')
    request(@discussion, token: @phone, post: resolve)
    check(request(@discussion).dig('threads', 0, 'resolved'), 'Owner could not resolve')
  end

  def switch_branches
    head = File.join(@checkout, '.git', 'HEAD')
    original = File.binread(head)
    begin
      File.write(head, "ref: refs/heads/elsewhere\n")
      request(@drafts, token: @phone, post: save(draft('Wrong branch')), status: 503)
    ensure
      File.binwrite(head, original)
    end
  end

  def replace_during_upload
    stream = request('/api/events', token: @phone, upgrade: true, status: 101)
    hint(stream)
    socket = self.socket
    body = JSON.generate(save(draft('Late send after phone reset')))
    headers = ["POST #{@drafts} HTTP/1.1", "Host: 127.0.0.1:#{@port}", "X-Mr-Review-Build: #{@build}",
               *generation_headers(@phone), "Authorization: Bearer #{@phone}", 'Content-Type: application/json',
               'Connection: close', "Content-Length: #{body.bytesize}"]
    socket.write(headers.join("\r\n") + "\r\n\r\n" + body[0, 1])
    old = @generations.fetch(@phone)
    change = { device: old.fetch('device'), replacement: SecureRandom.uuid }
    updated = request('/api/generation', token: @phone, post: change)
    check(updated['service'] == old['service'], 'Phone reset changed the service')
    frame = Timeout.timeout(5) { stream.read(2) }
    check(frame.nil? || frame.getbyte(0) == 136, 'Old phone stream survived replacement')
    socket.write(body[1..])
    check(socket.gets.to_s.include?('409'), 'Accepted stale upload')
    request('/api/changes', status: 409, token: @phone)
    request('/api/sync', token: @desktop)
    stop
    start
    check(request('/api/generation', token: @phone, post: change) == updated, 'Lost acknowledgement after restart')
    request('/api/generation', token: @phone, post: change.merge(device: SecureRandom.uuid), status: 409)
    request('/api/generation', token: @phone, post: { device: updated['device'], replacement: old['device'] }, status: 409)
    @generations[@phone] = updated
    check(request(@drafts, token: @phone).empty?, 'Stale draft survived')
    device = JSON.parse(command('devices')).first
    check(device['lastSeen'] && device['api'] == @build && device['platform'] == 'mac' && device['appBuild'] == '1.0 (4)',
          'Missing last authenticated release')
  ensure
    socket&.close
    stream&.close
  end

  def revoke_during_upload
    grant = JSON.parse(command('devices')).last
    socket = self.socket
    body = JSON.generate(save(draft('Revoked before body completed')))
    headers = ["POST #{@drafts} HTTP/1.1", "Host: 127.0.0.1:#{@port}", "X-Mr-Review-Build: #{@build}",
               *generation_headers(@desktop), "Authorization: Bearer #{@desktop}", 'Content-Type: application/json',
               'Connection: close', "Content-Length: #{body.bytesize}"]
    socket.write(headers.join("\r\n") + "\r\n\r\n" + body[0, 1])
    command('revoke', grant.fetch('id'))
    socket.write(body[1..])
    check(socket.gets.to_s.include?('401'), 'Revoked upload succeeded')
    check(socket.read.match?(/^X-Mr-Review-Revoked: 1\r$/i), 'Mid-upload revocation lacked confirmation')
    check(request(@drafts, token: @phone).empty?, 'Revocation failed to stop a write')
  ensure
    socket&.close
  end

  def recover_private_work
    pending = draft('Still unsent')
    request(@drafts, token: @phone, post: save(pending))
    stop
    preview = command('reset', '--preview')
    check(preview.include?('1 plan drafts'), 'Preview missed private drafts')
    exported = JSON.parse(command('export-drafts'))
    check(exported[@review['id']] == [pending], 'Reset lost private work')
    command('reset', '--confirm')
    check(JSON.parse(command('export-drafts')) == exported, 'Reset erased a protected draft')
    start
    request(@drafts, token: @phone, post: save(pending), status: 409)
    @generations[@phone] = request('/api/generation', token: @phone, post: { device: @generations[@phone]['device'] })
    check(request(@drafts, token: @phone) == [pending], 'Existing pairing or draft failed after reset')
    check(!File.exist?(@marker), 'Untrusted checkout executed')
  end
end
