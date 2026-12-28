# frozen_string_literal: true

require 'rexml/document'
require 'tmpdir'

# Swift Testing can exit successfully with a disabled test or an empty filter.
# Tie the required exchanges and their ordering checks to actual test results.
module WorldChecks
  REQUIRED = {
    'Coverage' => %w[exchanges inventoryDetectsMissingStaleAndUnexecutedRows],
    'Dispatch' => %w[
      macCombinesOnlyExactReceiptsAfterPhoneLosesSubmitReply
      heldWritesDoNotReplayAndOnlyVerifiedDiscardReleasesDraft
      providerRejectsUnselectedTargetsAndExtraWrites
      cancellationDuringFeedbackKeepsThePriorStage
      replyAndThreadActionsStayOnTheInspectedConversation
      discussionAccessChangesWhileAPrivateReplyIsInFlight
      staleReadAfterSaveRetainsTheAcknowledgedDraft
    ],
    'Recovery' => %w[
      offlineRelaunchResumesWithoutDisturbingLaptop restartPersistsTheAcknowledgedPost
      resetRejectsRetiredWritesAndKeepsPairings revokedDeviceCannotRestoreAReplyInFlight
    ],
    'Handoff' => %w[sharedVersionAndIndependentCopy oneCopyThroughoutRetry],
    'Shapes' => %w[pairedReadersOpenSharedReview],
    'Assets' => %w[truncatedFigureCannotPoisonAConditionalRead],
    'Wire' => %w[conditionalReadRequiresTheSamePageAndConfirmedAuthority],
    'Connection' => %w[requestFailuresPrecedeTheWrite changedBuildCannotAuthorizeCachedDiscussion],
    'RecordingBoundaries' => %w[
      firstFailureBeyondTheLimitIsInspectableButCannotReplay
      setupFailureBeforeTheFirstActionCanBeOpened reversingTwoReceiptsFailsEvenWhenCountsMatch
    ]
  }.freeze

  def self.verify(paths)
    missing = REQUIRED.flat_map do |suite, names|
      names.map { |name| "MrReviewServiceCoreTests.ReviewTestWorldTests#{suite}/#{name}" }
    end
    paths.each do |path|
      REXML::Document.new(File.read(path)).elements.each('//testcase') do |entry|
        next if entry.elements['skipped'] || entry.elements['failure'] || entry.elements['error']

        missing.delete("#{entry.attributes['classname']}/#{entry.attributes['name'].split('(').first}")
      end
    end
    abort "Missing review checks: #{missing.join(', ')}" unless missing.empty?
  end

  def self.run(tools, suite)
    # Each group has its own temporary receipt. Bound the number of simultaneous
    # repositories on the Mac job while keeping the isolation tests parallel.
    heavy = "#{suite}(Dispatch|Coverage|Shapes)"
    groups = [['--filter', suite, '--skip', heavy], ['--filter', heavy]]
    Dir.mktmpdir('review-checks-') do |folder|
      reports = groups.map.with_index do |options, index|
        file = File.join(folder, "group-#{index}")
        system(*tools, '--skip-build', *options, '--xunit-output', "#{file}.xml", exception: true)
        "#{file}-swift-testing.xml"
      end
      verify(reports)
    end
  end
end
