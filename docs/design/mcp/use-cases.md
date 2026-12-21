# Use cases

What sessions and the user need from the MCP server, ranked from the transcripts ([`research.md`](research.md)) and the user's additions. Each row's reads and writes feed [`requirements.md`](requirements.md). Part of the [MCP server's design](README.md).

## Ranked

Ranked by how often each occurs, weighted by how many projects it spans.

| # | Use case | Evidence | Reads | Writes |
|---|---|---|---|---|
| 1 | Ask the user questions and get the answers back | 147 prompts, 44 sessions, 9 projects; 481 questions asked | Answers for this session, by question number | Post a batch of questions, with answer shapes |
| 2 | Find out where things stand and what's next | 21 prompts, 18 sessions, 5 projects; plan reads in most sessions | Current phase and its open items, open bugs, untested hand tests, focus, recent panel edits | None |
| 3 | Find items: search with filters | Added by the user (2026-12-05); 335 shell reads of task files in 9 projects (`grep`, `sed -n`, `head`), 17 greps for tags in 4 projects, 4 "list open bugs" prompts | Items matching text, filtered by project, kind, file, phase or section, open or done, priority and snooze, each with its handle | None |
| 4 | Record finished work | 61 ticks, 712 shell writes to task files | The item by handle | Complete or reopen an item by handle |
| 5 | Squash, tidy and reorganize a plan | 23 prompts, 6 projects | Done items by phase or section | Squash a phase or section, move an item or phase, carry open items into a new file |
| 6 | File a bug, task or idea | 15 prompts, 6 projects, plus bugs filed unprompted | Where items of that kind go in this project | Add an item to a file and section, in that file's format, with priority |
| 7 | Run and record hand tests | 13 prompts, 3 projects; 123 shell writes to the test files | Next tests to run, a test's steps | Pass or fail a test, with a result note; add a test |
| 8 | Hand a session one item | 10 prompts, 3 projects | An item by handle, with its file, section and spec pointer | None |
| 9 | Set priority or focus | 10 prompts, 2 projects; 7 priority edits | Focus, `#p0` items | Set priority, set focus |
| 10 | Learn Space Command's formats and rules | Briefs to at least 2 other projects; subagent preambles | The rules, as instructions and prompts, not as a tool | None |
| 11 | Snooze, posts, drafts, health | 3 snooze prompts; none for the rest | Snoozed or not, as a filter; posts, drafts and health are out of the first tool set (question 218) | Snooze; publish (later) |
| 13 | Send a task to a named agent, and hear back | Added by the user (2026-12-07). 918 messages between sessions in 82 sessions across 10 projects, about 100 handing over work and about 420 reporting it done (rough patterns); the commanders do this by hand today. Use case 8's 10 prompts are its manual form | Sessions the user can send to, by name and folder; for the agent, the item it was sent, with its handle, file, section and spec pointer | Panel: send the item to the agent. Agent: tick it done (use case 4) or post questions on it (use case 1) |
| 14 | Review what an agent sends back: a mock, with questions | Added by the user (2026-12-07). 24 prompts in 16 sessions across 6 projects are about mocks, many about finding or seeing one ("where's the mock?", "did you show the mocks?", "can you show me the mocks automatically?", a mock that didn't load from a session's scratchpad); 139 replies name a mock, in 33 sessions across 8 projects. One prompt asks for lists as a static page with a choice and a reason per row, to copy back | Panel: what's waiting for review, each with its file or link and its questions | Agent: send something for review (a file or link, a title, its questions). Panel: answers go back to the agent |
| 12 | Recap finished work over a period | Added by the user (2026-12-07); no prompts in the transcripts. Closest is carrying last month's open items into a new log (use case 5) | Items finished in the period, by project, with when; posts published; what's still open in the same phases | None |

Use case 1 is the clipboard round trip the user called clumsy, and 10 is the teaching nothing does today: the two problems in `brief.md` › Why. Use case 2 is what `sc writes` began to cover. Use case 3 is the read most of the others rest on: a session finds an item before it ticks, moves, prioritizes or hands it on, and today it does that with `grep` on the files, without Space Command's tag rules (code blocks, aliases, file and heading levels). Use case 12 sits outside the ranking, since the user added it without transcript evidence.

Use case 13 may be the main one (the user, 2026-12-07). It closes a loop the others only cover in parts. The user right-clicks a task in the panel and sends it to a named agent. The agent gets the item with its handle and spec pointer (8), works it, and either tells Space Command it's done, which ticks it (4), or posts questions on it, which land in the panel to answer (1). Today the commander sessions run this loop by hand: a brief goes out, "built, ticked, pushed" comes back, and the user follows it in the chat. It's listed above 12 because the message counts back it.

Use case 14 is 13 in reverse (the user, 2026-12-07): an agent sends the user something to review. Today a mock arrives as a path in the chat, beside numbered questions. The user has to find the reply, open the file (or ask for it to be shown), answer the questions by number, and send the answers back. With the server, the agent sends a review request: the file or link, a title, and its questions. It's written as a task, waits under its project and at the top of Today, and the user opens it, answers in place, and sends the answers back as Send to Session does. It stays until the agent marks it complete. Mocks are the first case; post drafts, screenshots and docs fit the same shape (`brief.md` › Decided › Review requests).


## Example prompts by use case

The user asked for real prompts behind each use case (2026-12-07), to check that the table's summaries cover them. These are the user's own prompts from the transcripts, trimmed with "…", with people's names and job details left out; replies and session messages aren't quoted. The project is in brackets. Each set ends with what the examples add to the table's row, if anything.

**1. Ask questions and get the answers back.**

- "1. explain / 2. re-ask / 3. re-ask / 4. re-ask … summarizing questions requires re-asking or I don't see the context" [thwarter]
- "Decisions don't list questions clearly, re-state" [thwarter]
- "1. needs more detail / 2. yes / 3. yes, but ask questions before starting each draft / 4. yes" [thwarter]
- "… note: these compound numbered questions are confusing to follow." [Space Command]
- "proceed to finish phase 8. ask questions" [thwarter]
- "mock rule is to show it to human? then re-ask questions" [Not a Chef]

Covered. The examples add two things: the user often asks for questions as part of a task ("ask questions"), and the answers are terse (yes, a letter, "re-ask"), so each question must stand alone when its answer comes back. Both belong in the instructions' Q&A rules.

**2. Where things stand and what's next.**

- "what's next?" (4 times, in Space Command and scorekeep)
- "what's next to test?" [Space Command]
- "what's next, other than testing?" [Space Command]
- "what's next before release?" [Space Command]
- "where are we in our tasks? squash, summarize" [Not a Chef]
- "review the current plan, readme, requirements, and design. let's talk about where this project is, then what's next." [thwarter]

Covered. "What's next" is often paired with a squash (use case 5), so the two prompts may want to be one.

**3. Find items: search with filters.**

- "list open bugs" [warped-cards]
- "review TODO.md and list tasks we can complete" [Space Command]
- "are there any food related TODOs?" [Not a Chef]
- "what test checklist do we need for phase 18?" [Space Command]
- "what's on the list now? What's clearly missing?" [job-search-tools]

Covered. "Food related" is a topic, not a tag, so text search matters as much as the filters.

**4. Record finished work.**

- "All good, track this as complete." [job-search-tools]
- "let's call this fixed. I'll continue to monitor and test." [Space Command]
- "T237 confirmed fixed for all cases" [Space Command]

Covered, with a caveat: only these 3 prompts ask for a tick in words. The 61 ticks mostly came without one, after a session finished work or heard a test passed, so the tool's description, saying when to tick, matters more than a prompt.

**5. Squash, tidy and reorganize a plan.**

- "move phase 19 after phase 20" [Space Command]
- "squash plan, list next possible steps." [thwarter]
- "then update phase 5 objectives: move items out if they fit in a future phase or squash completed items." [thwarter]
- "review all TODOs and consolidate. Let's put together a plan.md if there is not one." [job-search-tools]
- "review progress, plan, bugs: squash, rationalize/review for quality + accuracy, and plan path to release" [Space Command]
- "review last month's log and carry over any incomplete task or research idea. I'll review this list before committing." [Not a Chef]

Mostly covered. The last one isn't: carrying open items from one log into the next (a month's log into the new month) is a move between files, not within a plan. Added to the row's writes as "carry open items into a new file".

**6. File a bug, task or idea.**

- "bug: resizing from the top edge shows the cursor change, but it's not possible to size from that edge. …" [Space Command]
- "add bug: … it should remove their best 2 hands I think." [warped-cards]
- "bug to track: player should be able to zoom and pan the maze to see other players" [warped-cards]
- "Let's add a task for us to create some test worlds, to test the engine and syntax. …" [thwarter]
- "… please add a task to convert the site to hugo …" [scorekeep]

Covered. "bug:" at the start of a prompt is the user's habit, and the instructions should say a session files it without asking where.

**7. Run and record hand tests.**

- "T178 looks good" [Space Command]
- "T155 --> go" [Space Command]
- "1. T190 checks out / 2. will test shortly / 3. next up / 4. roger that" [Space Command]
- "merge this down and I'll playtest tomorrow." [scorekeep]

Covered. Test results often arrive inside numbered answers to questions, so use cases 1 and 7 meet: an answer can pass a test.

**8. Hand a session one item.**

- "let's work on this: ␣⌘ Copy · in job-search-tools / … then ask questions, and outline a document that I can expand on." [job-search-tools]
- "what's this TODO refer to? ␣⌘ Copy · in job-search-tools / …" [job-search-tools]
- "lets work on bugs in order" [Space Command]
- "should we finish phase 5?" [thwarter]

Covered. "What's this TODO refer to?" is the case for returning the item's surroundings and spec pointer with it, which the row already reads.

**9. Set priority or focus.**

- "what's required for this task, and how important is it? …" [Space Command]

Thin. Of the matches I read, most were false positives: an app feature called a focus view, or testing the `#p0` block, so the table's 10 prompts overstate it. The row stands on the 7 priority edits in `BUGS.md` and the user's list of reads (`claude.md`, question 14), not on prompts.

**10. Learn Space Command's formats and rules.**

- "build a TODO.md file with a ranked list of human tasks that I'll work through, check with @"space-command commander" for format instructions (as we'll use space-command to work through it)." [job-search-tools]
- "work on "materials for every application" next, ask questions here (check with @"space-command commander" for question format)" [job-search-tools]
- "note this paste format differs from space command (see @"space-command commander" for details)" [job-search-tools]
- "check with @"space-command agent" for details on git usage and ensure everything is committed. also check about TODO format, and documentation conventions." [thwarter]

Covered. Every example routes through this repo's sessions, which is the teaching the MCP's instructions would replace.

**11. Snooze, posts, drafts, health.**

- "how is snooze supposed to work? is there a place to see snoozed tasks?" [Space Command]
- "how are snoozed items revived and resolved?" [Space Command]
- "commit and publish again, after reviewing the cauli post" [Not a Chef]

Covered. Both snooze prompts ask how the app works, not for a snooze, which supports keeping it last. The post prompt is a site deploy, not a Space Command write.
