# Testing

Hand tests for ␣⌘ Space Command for VS Code. Install with `scripts/install.sh` first, then open a Markdown file in VS Code.

## 0.2.0

- [ ] V1. On `- [ ] call the vet #todo`, run Space Command: Mark Done or Reopen from the palette. It reads `- [x] call the vet #todone`; ⌘Z puts it back in one step. #p0
- [ ] V2. Right-click a task line. Space Command's commands are in the menu, with P0 to P4 and Remove Priority under Priority, and none of them show in a file that isn't Markdown. #p0
- [ ] V3. Select three task lines and some prose, and choose Priority › P1. Each task gets `#p1`, the prose doesn't, and one ⌘Z undoes all three. #p0
- [ ] V4. With the cursor on `### Errands #todo` over two open boxes, Mark Done or Reopen says to complete them one by one; Complete All Under Heading ticks both. #p0
- [ ] V5. Open in Space Command on a task line opens Space Command at that task. Try a task with `&` and `+` in it too. #p0
- [ ] V6. In a file with Windows line endings (CRLF in the status bar), Complete All Under Heading keeps them CRLF. #p0
