# ␣⌘ Space Command for VS Code

An extension for writing tasks in VS Code, Cursor and VSCodium, approximating [Space Command for Obsidian](../obsidian/). [Space Command](https://space-command.ca), the Mac app, finds and tracks your `#todo`, `#idea` and `#principle` lines; this helps you write them, and takes you to and from Space Command at a line.

Early days: 0.1.0 loads and shows its version, and the writing commands come next ([`PLAN.md`](PLAN.md)). The design is [`docs/design/vscode-command.md`](../../docs/design/vscode-command.md), and the rules every integration keeps are in [`integrations/README.md`](../README.md).

## Building

```bash
npm install
npm run build
npm test
scripts/install.sh   # packages a .vsix and installs it into VS Code, Cursor and VSCodium
```

`scripts/install.sh --package` stops at the `.vsix`, in `dist/`. To install it by hand, run `code --install-extension dist/space-command-<version>.vsix`, or choose Install from VSIX… in the Extensions view's … menu.
