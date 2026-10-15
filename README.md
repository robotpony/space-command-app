# ␣⌘ Space Command for macOS

This is a sidebar-style utility for macOS that scans a set of configured folders for:

1. Finds project folders and documentation vaults and offers to manage TODOs, posts, and other things found in Markdown and text files.
2. It monitors those files and folders for changes.
3. It allows you to view and work through tasks, on a per project basis.

The tool is based on ~/projects/obsidian/warped-command, a similar tool for Obsidian. I realized the tool would be more useful outside of Obsidian, which is a relatively obscure tool for working with markdown.

## Mega Awesome Features

1. Manage ideas, tasks, goals, and focus, using plain text.
2. Manage blog posts for text-based blogging systems, including front-matter, templates, and formatting.
3. Manage tasks and content in other standard file types, including a projects view, website and blog view, and so on.
4. Given knowledge of text things, manage text in the clipboard, including reformatting Markdown from the terminal, source code, etc. It can also format ligatures, which is a nerdy way to say that it makes tiny text things look neat.
5. Summarizes changes in projects, detecting when project front-matter hasn't been updated (and reminding humans to review).
6. FOCUS. Help humans focus on imporant things, next things, and occasionally tidying up projects. 
7. Encourage great project setup, based on common templates. This will start out encouraging common Github and LLM conventions.


### Ideas, tasks, etc.

Tasks can be organized into sections. These sections are managed as a thing, as a block of things that need to be done.

```
### This is a category or section #todo

- [ ] This is a single TODO
- [ ] This is an important task #p0
- [ ] This is an outlier, an idea #idea
- [x] ~~This task is complete and is struck-through~~
```

Tasks can also come from individual lines:

```
There some text here, and more text.

Oh, I randomly had an #idea

~~And this line has a task that is complete #todo~~

And more text.
```

And, for the older folks in the room, tasks can come from standard task files, like `PLAN.md`. These files do not need the standard decoration, though they can contain them. These files will be documented individually and it will be possible to configure your own custom format files, as we're all unique butterflies, and we tend to have our own systems for tracking things.
