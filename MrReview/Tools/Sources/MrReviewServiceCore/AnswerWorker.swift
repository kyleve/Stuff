import Foundation
import MrReviewAPI
import MrReviewDocuments

extension Library {
    private func route(_ series: String) -> AgentRoute? {
        // Agent authorization belongs to the primary checkout only. A second
        // worktree with an identical series must never inherit that route.
        guard !series.contains("/"),
              let registration = state.registrations[series] else { return nil }
        return model?.route(series: series, identity: registration.identity)
    }

    private func confirmedAgent(_ series: String, id: String?) throws -> String {
        guard let agent = route(series)?.publicAgent, agent.id == id else {
            throw DiscussionError
                .conflict(
                    "The Codex connection changed or is unavailable. Refresh and confirm the destination.",
                )
        }
        return agent.id
    }

    func answers(id: String, token: String) throws -> ImmediateAnswers {
        let series = try selected(id, token: token)
        let (source, name) = try plan(series)
        let discussion = try source.documents.discussion(series: name)
        try selected(id, token: token)
        return (state.answers[id] ?? AnswerLedger()).report(
            discussion,
            agent: route(series)?.publicAgent,
        )
    }

    /// Called inside the portable writer's lock, after validating the new
    /// event and before installing it. A crash can leave permission without
    /// the event, which cannot dispatch. Replaying an event grants nothing.
    func permit(
        id: String,
        token: String,
        mutation: DiscussionMutation,
        discussion: ReviewDiscussion,
        recordID: String,
        event: DiscussionEvent,
    ) throws {
        let thread = discussion.threads.first { $0.id == recordID }
        guard let target = AnswerTarget.beforeInstall(event, recordID: recordID, previous: thread)
        else { return }
        // A second device can turn what looked like a new post into a
        // follow-up. Never add unseen messages to the approved model input.
        if thread != nil, mutation.authorizingDigest != discussion.digest {
            throw DiscussionError
                .conflict(
                    "The conversation changed. Review the conversation before requesting an answer.",
                )
        }
        let series = try selected(id, token: token)
        let permission = try AnswerPermission(
            target: target,
            grantID: authorize(token).id,
            agentID: confirmedAgent(series, id: mutation.agentID),
            events: (thread?.events ?? []) + [event],
        )
        var next = state
        next.answers[id, default: AnswerLedger()].permissions[target.assignmentID] = permission
        try store.save(next)
    }

    func retry(id: String, token: String, request: ImmediateRetry) throws -> ImmediateAnswers {
        if let association = request.association {
            try checkAssociation(
                association,
                reviewID: id,
                token: token,
            )
        }
        let series = try selected(id, token: token)
        guard UUID(uuidString: request.id)?.uuidString.lowercased() == request.id
        else { throw Access.invalid }
        if let previous = state.answers[id]?.retries[request.id] {
            guard previous == request
            else {
                throw DiscussionError.conflict("Use a new retry ID for a different request.")
            }
            return try answers(id: id, token: token)
        }
        let permission = try documents.withReviewScope(series: series) { scope in
            let target = AnswerTarget(
                threadID: request.threadID,
                requestID: request.requestID,
                assignmentID: request.assignmentID,
                openingID: request.openingID,
            )
            guard scope.discussion.issues.isEmpty,
                  scope.discussion.digest == request.discussionDigest,
                  let thread = scope.discussion.threads.first(where: target.pending),
                  state.answers[id]?.permissions[target.assignmentID]?.active != true
            else {
                throw DiscussionError
                    .conflict("Refresh the question and check who is answering before retrying.")
            }
            try selected(id, token: token)
            return try AnswerPermission(
                target: target,
                grantID: authorize(token).id,
                agentID: confirmedAgent(series, id: request.agentID),
                events: thread.events,
            )
        }
        var next = state
        next.answers[id, default: AnswerLedger()]
            .permissions[permission.target.assignmentID] = permission
        next.answers[id]?.retries[request.id] = request
        try store.save(next)
        try refresh()
        return try answers(id: id, token: token)
    }

    private func authorizedSeries(_ permission: AnswerPermission, id: String) throws -> String {
        guard listening, !isStopped,
              let current = state.answers[id]?.permissions[permission.target.assignmentID],
              current.replyID == permission.replyID, current.active,
              state.grants.contains(where: { $0.id == permission.grantID }),
              let (series, registration) = state.registrations.first(where: { $0.value.id == id }),
              route(series)?.publicAgent.id == permission.agentID,
              try documents.seriesIdentity(series: series) == registration.identity
        else { throw Access.denied }
        return series
    }

    /// Reconcile permissions even after an interrupted append. Only verified
    /// replies prove delivery. End a stale assignment before starting another.
    func reconcileAnswers(_ next: inout LibraryState) {
        for (id, ledger) in next.answers where ledger.permissions.values.contains(where: \.active) {
            var snapshot: ReviewDiscussion?
            for (key, var job) in ledger.permissions where job.active {
                do {
                    let series = try authorizedSeries(job, id: id)
                    let conversation = try snapshot ?? documents.discussion(series: series)
                    snapshot = conversation
                    if job.delivered(in: conversation) {
                        job.finish(.answered)
                    } else {
                        _ = try job.context(conversation)
                    }
                } catch {
                    job.finish(.cancelled)
                }
                next.answers[id]?.permissions[key] = job
            }
        }
    }

    func scheduleAnswer() {
        guard listening, !isStopped else { return }
        let candidates = state.answers.flatMap { id, ledger in
            ledger.permissions.values.filter(\.active).map { (id, $0) }
        }
        if let active = runningAnswer {
            if !candidates.contains(where: { $0.1.replyID == active.replyID }) {
                active.task.cancel()
            }
            return
        }
        guard let (id, job) = candidates.min(by: { $0.1.queuedAt < $1.1.queuedAt }) else { return }
        let task = Task { await runAnswer(job, id: id) }
        runningAnswer = RunningAnswer(replyID: job.replyID, grantID: job.grantID, task: task)
    }

    private func checkpoint(_ job: AnswerPermission, id: String) throws {
        guard let current = state.answers[id]?.permissions[job.target.assignmentID],
              current.replyID == job.replyID, current.active, !isStopped
        else {
            throw Access.stale
        }
        var next = state
        next.answers[id]?.permissions[job.target.assignmentID] = job
        try publish(next, inventory: summaries)
    }

    private func confirmDispatch(_ job: AnswerPermission, id: String) throws {
        try Task.checkCancellation()
        let series = try authorizedSeries(job, id: id)
        try documents.withReviewScope(series: series) { scope in
            _ = try job.context(scope.discussion)
            _ = try authorizedSeries(job, id: id)
        }
    }

    private func runAnswer(_ original: AnswerPermission, id: String) async {
        var job = original
        do {
            let series = try authorizedSeries(job, id: id)
            if job.preparedReply == nil {
                guard let model, let destination = route(series),
                      destination.publicAgent.id == job.agentID else { throw Access.unavailable }
                job.state = .answering
                try checkpoint(job, id: id)
                let context = try documents.withReviewScope(series: series) { scope in
                    _ = try authorizedSeries(job, id: id)
                    return try job.context(scope.discussion)
                }
                try Task.checkCancellation()
                let result = try await model.answer(
                    context.prompt(series: series),
                    route: destination,
                ) {
                    try await self.confirmDispatch(original, id: id)
                }
                try Task.checkCancellation()
                _ = try authorizedSeries(job, id: id)
                try job.prepare(context.attributed(result, forked: destination.thread != nil))
                try checkpoint(job, id: id)
            }
            guard let body = job.preparedReply else { throw Access.unavailable }
            let approved = job
            let target = job.target
            let mutation = DiscussionMutation(id: job.replyID, action: .reply(
                threadID: target.threadID,
                requestID: target.requestID,
                assignmentID: target.assignmentID,
                openingID: target.openingID,
                body: body,
            ), viewed: job.viewed)
            _ = try documents.apply(
                series: series,
                mutation: mutation,
                actor: AnswerPermission.actor,
                handler: .immediate,
                validate: { scope in _ = try approved.context(scope.discussion) },
                authorize: {
                    try Task.checkCancellation()
                    _ = try self.authorizedSeries(approved, id: id)
                },
            )
            job.finish(.answered)
        } catch {
            // Do not expose model errors or input in logs or to another grant.
            // Reconciliation verifies any reply installed before the failure.
            job.finish(
                .failed,
                reason: "Codex could not finish this answer. Check the Mac connection and linked conversation, then retry or move it to the batch.",
            )
        }
        if let current = state.answers[id]?.permissions[job.target.assignmentID],
           current.replyID == job.replyID, current.active, !isStopped
        {
            do {
                try checkpoint(job, id: id)
                try refresh()
            } catch {
                diagnostics.record(.scanFailed, .zero)
                // A failed checkpoint leaves the durable state uncertain.
                // Resume on the next ordinary reconciliation.
                runningAnswer = nil
                return
            }
        }
        runningAnswer = nil
        scheduleAnswer()
    }
}

struct RunningAnswer {
    let replyID: String
    let grantID: String
    let task: Task<Void, Never>
}
