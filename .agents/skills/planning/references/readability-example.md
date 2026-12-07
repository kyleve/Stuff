# Explain why an assignment changes

This passage from the [Mr Review proposal](https://github.com/kyleve/Stuff/blob/2bd370f5caa5babee9f18db4199b8bde2ac4e243/Plans/2026-12-06-plan-review/04-review.md#change-who-answers) describes how a question moves between two agents.

> Under the series lock, require the expected unanswered request, current assignment and open lifetime. Install a new assignment and retire the old one together.

The original paragraph explains the race a few sentences later. Moving the example ahead of the locking rules gives the reader a reason to care about the assignment.

## Which agent can still answer?

You put a question in a batch. While the agent is working, you switch to **Ask now**, then change your mind and move it back to the batch. The Mac saves both moves. The first agent finishes a moment later. Should its answer appear?

We propose dropping that late answer. Each move gives the question a new assignment. Even though the screen says **Batch** again, only the agent working on the newest assignment can post. You can change your mind without waiting for cancellation or getting two replies.

If the answer arrived just before the move, keep it visible and offer to start a new question.

### How to enforce that choice

Use the same lock for moving a question and posting an answer. While holding it, check that the question is still unanswered, the thread has stayed open and the assignment still matches. Replace the assignment in one operation when moving. Test both orders, including a move away and back.

---

For the readability pass, ask the reader to predict what appears on screen. For the technical pass, check whether the move and the reply can both succeed for the old assignment. Both questions matter, and the second needs access to the proposed implementation.
