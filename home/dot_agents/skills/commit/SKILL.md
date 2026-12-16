---
name: commit
description: Commit staged changes with a terse Conventional Commit message, then report the message used.
argument-hint: "Optional context for the message"
disable-model-invocation: true
---

The user typed `/commit`: that is their explicit approval for one local commit of the staged changes. Staging, amending, and pushing stay with the user.

1. **Write the message.** Read [`/commit-message`](../commit-message/SKILL.md) and follow its Input, Rules, Examples, and Auto-Clarity sections. Its Output Contract is replaced by the steps below. Treat any arguments as context for the message. If the index is empty, reply `No staged changes.` and stop.
2. **Commit the index as it stands.** Pass the message on stdin with a quoted heredoc, so the shell leaves it untouched:

   ```bash
   git commit -F - <<'EOF_MSG'
   <message>
   EOF_MSG
   ```

   If the commit fails, for example on a hook or signing error, report the error and the unused message, then stop. Keep hooks and signing on.
3. **Report from Git, not from memory.** Read the result with `git log -1 --format='%h%n%B'` and `git status -sb`, then reply with:
   - that it is committed, with the short hash, the branch, and "not pushed"
   - the full message in a code block
   - any changes left out of the commit, only if there are some
