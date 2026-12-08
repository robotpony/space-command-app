# Testing

One line per test, to tick in Show › Tests. Steps are in `TESTING-STEPS.md`, under the same number and in the same order. A note goes on an indented `Result:` line under its test, only when there is something to say.

### Reading and writing files

- [x] T173. Every in-place write uses the edit card
- [x] T136. ⌘Z undoes in order, squashes included
- [x] T172. Squash a finished phase
- [x] T135. The squash notice
- [x] T158. A whole file to triage, an unnumbered plan, and filing a copy
- [x] T156. Triage lists, from a file and from a copy
- [x] T115. A heading's project tag covers its section
- [x] T112. A grouped BUGS.md reads as a list
- [x] T110. Tags at file and heading level
- [x] T104. A ticked comment task still counts as done
- [x] T45. New Round
- [x] T44. Three-state test boxes
- [x] T42. Tests stay out of Tasks
- [x] T39. Today keeps file order
- [x] T38. Rows keep their file order
- [x] T24. A PLAN.md in a new subfolder shows up
- [x] T22. Settings › Tasks › Task files
- [x] T13. Today lists new lines, not whole files
- [x] T6. Unsnooze

### First run and the panel

- [ ] T246. Faint text is readable, and darker under Increase Contrast
- [ ] T244. A fresh install asks about update checks on its second launch
- [x] T234. Watched folders open their own pages #p0
- [x] T238. A watched folder's name, and a submodule offered once #p0
- [x] T243. Settings in the panel's colours, dark and light #p0
- [x] T233. Settings in System Settings' style: ‹ ›, header cards and group headings #p0
- [x] T226. The stoplights show in dark mode
- [ ] T220. A click on the open tab does nothing
- [x] T197. The panel waits at launch rather than asking for folders
- [x] T191. The cut settings are gone, and what they did stays
- [x] T185. Dragging the panel by its empty space
- [x] T137. Reopen where you left it
- [x] T96. No top border docked, and Dock to screen edges
- [x] T69. The panel takes the keyboard and first click from another app
- [x] T66. A self-contained test run, and the welcome's two ways in
- [ ] T57. The tour
- [ ] T43. Resizing the panel
- [ ] T41. About over a full-screen app
- [ ] T40. About's close button
- [ ] T37. Show in Dock keeps Settings and the badge
- [ ] T18. Key commands reach the panel however it is shown
- [ ] T2. Dragging the panel floats or docks it

### Today, Tasks and Projects

- [ ] T264. A snoozed row's moon sits in the box's place
- [ ] T262. Unsnoozed today leads New
- [ ] T261. Today › Snoozed samples the week, and Stale no longer lists snoozes
- [ ] T260. Tasks › Snoozed lists Waking and No date, and its moon unsnoozes
- [ ] T259. A dated snooze, and S for a default length
- [ ] T255. A testing guide has no tests #p0
- [ ] T254. Tasks with a project picked counts as its page does #p0
- [ ] T253. A project's name opens its page on Today #p0
- [ ] T250. A bugs file's section is named by its file
- [ ] T249. Project info and Site info start open
- [x] T237. A filter on Tasks leaves Today alone
- [x] T236. The p0 card's rows are task rows
- [x] T235. Every tick fills the box, then strikes, then holds
- [x] T231. A test fixture's comments don't head a group #p0
- [x] T192. How search feels while you type
- [x] T186. Rename a project
- [x] T184. A project's card leads every tab
- [x] T183. Today with a project picked shows what's next
- [x] T174. Every filter bar names only the choice that is on
- [x] T170. A file being edited rises in its project and on Today
- [x] T169. Controls name themselves on hover
- [x] T160. The title's separator, and long names when narrow
- [x] T134. Today's draft and latest-copy lines
- [x] T131. All projects in the picker, All titles, and Today's search
- [x] T199. The picker's Today follows All today
- [x] T198. The picker's activity bars line up on the right
- [x] T130. Four tabs, and the project picker
- [x] T125. Hiding the filter bar
- [x] T118. Activity bars follow a project's age
- [x] T95. Project info folds out in the project card
- [x] T25. Today caps rows per project, with N more
- [x] T7. Quiet Mode

### Focus

- [ ] T256. The focus card stays on top, never in the header #p0
- [ ] T252. A focused project's count matches its page #p0
- [ ] T251. A project's focus is its project page #p0
- [x] T240. A focused file's last task moves the card on, with no offer #p0
- [x] T230. A project's focus detail draws its tasks as Tasks does #p0
- [x] T205. Copy on the focus card, whatever the focus
- [ ] T167. The `#p0s` focus ends when lowered or snoozed, and leaves out tests
- [ ] T159. Focus the `#p0s`, from Today's card and the menu bar mark
- [ ] T157. The slim focus card, its detail and Tick All
- [ ] T128. A long focus stops at half the panel
- [ ] T111. Peek and Skip on the focus card
- [ ] T109. Focus a project or a phase
- [ ] T103. Focus a section or a file
- [ ] T86. Tag chips have a gap; the offer's file line is short
- [ ] T85. The focus offer says where it came from
- [ ] T84. A post's focus card
- [ ] T82. A post's focus ends on publish
- [ ] T76. `#focus` in a post's title
- [ ] T73. Tasks in a post, and a file as the focus
- [ ] T47. A task focused by its heading is put aside with Snooze
- [ ] T4. Lists scroll cleanly under the pinned focus card
- [ ] T3. Queued focus items show as rows on Today
- [ ] T1. Focusing adds to the queue: Focus Now, Cancel, Focus Next

### Posts and Preview

- [x] T242. Preview opens the site behind the panel, in front, or not at all #p0
- [x] T241. Site info's Preview row is its own line while Preview starts #p0
- [x] T232. Preview starts and stops, with its details in the site card #p0
- [x] T229. ▶ on every site's group and project card, stopped or running #p0
- [x] T228. A Preview command you set before 0.163.3 moves to each Hugo site
- [x] T227. Settings › Sites lists sites, each with its own page
- [ ] T225. Preview on each real starter blog
- [ ] T224. Every kind of site inside a project is a project
- [ ] T221. A click on a post opens its detail
- [ ] T218. Posts while catching up at launch
- [ ] T217. Preview on Astro
- [ ] T216. Publish, Unpublish and New post on Astro
- [ ] T215. Astro sites on Posts
- [ ] T214. Preview on Eleventy
- [ ] T213. Publish, Unpublish and New post on Eleventy
- [ ] T212. Eleventy sites on Posts
- [ ] T210. Save to Post on Jekyll and Hexo
- [ ] T209. Preview on Jekyll and Hexo
- [ ] T208. New post on Jekyll and Hexo
- [ ] T207. Publish and Unpublish on Jekyll and Hexo
- [ ] T206. Jekyll and Hexo sites on Posts
- [ ] T196. New post on a blog
- [ ] T195. Settings › Sites names each site's system
- [ ] T194. Publish and Unpublish on a blog
- [ ] T193. A folder of dated posts becomes a blog
- [ ] T182. Preview names what Hugo removed, and the pages using it
- [ ] T181. A focus's detail shows Preview's error
- [ ] T180. Previews started together each get their own port
- [ ] T179. A post's detail shows Preview's error
- [ ] T166. A site's preview config is offered once
- [ ] T165. Preview renders to memory and links the address it opens
- [ ] T162. A post's title change is noticed
- [ ] T143. All posts, and a note as Today's draft in progress
- [ ] T142. Posts lists every project's writing, and the picker's groups
- [ ] T141. A post's buttons and labels
- [ ] T133. Live drafts get their own heading
- [ ] T132. A site that is not a project files its copies under its parent
- [ ] T127. Site details fold out, and site settings move to Settings
- [ ] T126. Live on Posts
- [ ] T87. A bracket sits against its tag chip
- [ ] T83. Preview on the post detail's card
- [ ] T80. Post titles and chip spacing
- [ ] T79. Tags stay where they are written
- [ ] T77. A post's detail
- [ ] T72. The year row on one line
- [ ] T50. A failed New post gets Preview's way out
- [ ] T46. Preview starts, opens pages, stops and reports errors

### Clipboard and Q&A

- [x] T263. Copies squash after 5 minutes, and a project's questions, images and files stay
- [ ] T219. An open image's tile fits the image
- [ ] T211. Copy for Claude on file and image tiles
- [x] T204. Keep Images and a site's image folder
- [x] T203. Files copied in Finder
- [x] T202. Make It a Folder Post, then one ⌘Z
- [x] T201. Save to Post into a page bundle
- [x] T200. Screenshots and images get tiles
- [ ] T189. Links underline on hover in an opened copy
- [ ] T258. The question log counts how each questions copy is answered
- [ ] T187. Send answers to a session
- [ ] T176. A hard-wrapped intro above copied questions reads as one line
- [ ] T171. An open copy's buttons are easy to hit; a near miss leaves it open
- [ ] T138. Clipboard's squash notice survives a hide
- [ ] T129. Copy from anything you can focus
- [ ] T123. Clipboard's Show choices
- [ ] T117. Questions wrapped by the terminal
- [ ] T116. Save as Reference from All copies
- [ ] T107. Copies are squashed
- [ ] T106. Questions copied from a terminal offer Q&A
- [ ] T90. A copy's scope annotation
- [ ] T89. A copy goes to the place in view
- [ ] T36. ⌘C copies the open tile
- [ ] T33. Wide Q&A chips stay in the panel
- [ ] T32. A Claude Code reply as Q&A
- [ ] T31. Q&A from a terminal and another agent
- [ ] T29. Q&A's note opens from a pencil
- [ ] T27. A questions copy gets a dot on the tab and tile
- [ ] T26. A copy's trash, and answering with Q&A
- [ ] T23. Clipboard names and the Format chip
- [ ] T16. Unindent tidies the ends
- [ ] T14. A Claude Code copy gets Reflow and Unindent
- [ ] T11. Copied links

### Integrations

- [ ] T188. The focus file
- [x] T190. Install the Claude Code plugin from its zip
- [x] T239. Integrations show a dot and a word #p0
- [ ] T175. Claude sessions see your edits from the panel
- [ ] T257. The plugin logs every check, empty ones too
- [ ] T21. Opening in Obsidian without the plugin
- [ ] T15. The Obsidian links

### Later, not this pass

- [x] T155. Stays responsive while a file opens, VS Code updating or not
- [ ] T70. Motion: rows fade, open and close up
- [ ] T30. Motion: rows open with a spring
- [ ] T19. Motion: a plan phase opens and folds as one block
- [ ] T10. Motion: Reduce Motion
- [ ] T5. Motion: the pause after a completion
- [ ] T119. Accessibility: the panel at a larger system text size
- [ ] T67. Licensing: Alpha, Demo, and ignores a line each
- [ ] T55. Licensing: a beta checks for updates on its own
- [ ] T54. Licensing: the release script's dry run
- [ ] T245. Licensing: the demo follows one project
- [ ] T247. Licensing: the demo's card and chip
- [ ] T248. Licensing: the demo keeps its project when a folder is added again
- [ ] T53. Licensing: a beta's last days, and after it ends
- [ ] T52. Licensing: a beta without a key is the demo
- [ ] T51. Licensing: Settings › Licence and the licence link
- [ ] T12. The usage log counts (Debug only)
