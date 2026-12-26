# Questions, round 10

From the consistency review of 2026-12-20, answered by Bruce 2026-12-25. Write under each `Answer:`, or answer by number in chat. Part of the [MCP server's design](README.md).

1. **Who does Send to Agent send to?** The spec sends a task to a named, running session. Since 2026-12-12 your lanes are background agents inside the commander's session, and they share its one connection. Recommended: the session stays the address, so a task goes to the commander, which hands it on. "Completed by" names the session, plus the lane when the agent gives one ("space-command commander, app").

   Answer: Yes, the session, with the lane as a label. Background agents share the session's one connection, so the engine can't verify a lane: show it, but never use it for permissions. (Bruce, 2026-12-25)

2. **Should the recipes and the formats ship as plugin skills instead of MCP prompts?** Claude can load a skill by itself; an MCP prompt is only documented for you to run, so "read the `formats` prompt" may not work. Skills also get the names the spec already uses (`/space-command:next`). The cost: a client other than Claude Code wouldn't get them. Recommended: yes.

   Answer: Yes. (Bruce, 2026-12-25)

3. **Should a session's write be refused when the line was reworded since it was read?** The spec says never guess, but the app's own locator accepts a reworded line when the lines around it still match. Recommended: yes for sessions, with the line as it reads now in the refusal. The panel stays as it is.

   Answer: Yes for sessions, as a strict option on Core's `Locator`, not a second one. Its last step accepts any line whose neighbours match, so a replaced line passes too; test that case. (Bruce, 2026-12-25)

4. **Does work finished outside Space Command count in the completions log and recap?** Many ticks are file edits, made in an editor or by an agent. The index already notes when it first sees an item done. Recommended: yes, logged with that time and "outside Space Command", leaving out items already done when a file is first read.

   Answer: Yes. Count each item once, since a branch switch can make old items look newly done, and the time is when it was seen, not when it was finished. (Bruce, 2026-12-25)

5. **When a session completes a `###` bug, does it move to › Fixed, as it does when you tick it in the app?** The spec leaves that move to the agent (question 213), but the app already does it. Recommended: yes, the same as the app; the agent still writes the version and commit.

   Answer: Yes, the same as the app. This changes the answer to question 213. (Bruce, 2026-12-25)

6. **Should the server teach only Space Command's own rules?** The conventions list also has your house rules: mock folders, preview ports, where screenshots go, asking before taking the screen. Other users would get those too. Recommended: yes. Keep the question rules, tags in backticks and review requests, and leave the rest to `CLAUDE.md` and the commander plugin.

   Answer: Yes. (Bruce, 2026-12-25)

7. **Should a small spike come before the engine process?** Three things are untested: a launch agent reached over XPC, whether it can read your granted folders without macOS asking again, and matching a relay to its session and agent. Recommended: yes, in `spikes/`, as Phase 2 did.

   Answer: Yes. Folder access first: if a launch agent can't read the granted folders, the engine's shape (question 228) has to change. (Bruce, 2026-12-25)

8. **Does the engine split wait for 1.0?** `PLAN.md` › Path to release puts the MCP in version 2, while Phase 24 names the split as next. It moves writes, settings and focus out of the app, and needs a full hand-test pass. Recommended: wait for 1.0, and run the spike now.

   Answer: Yes, wait for 1.0, and run the spike now. (Bruce, 2026-12-25)
