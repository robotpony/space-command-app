# Bugs

## Open

### Tag cloud shows pills with zero matching TODOs

**Found**: manual testing session.

**Repro**:
1. Do a thing.
2. See the bug.

- `renderActiveTodos` correctly excludes non-tasks.
- `renderProjects` uses a looser filter. #p1

### Should image files be scanned at all?

Worth reconsidering the whole approach here. #idea

```
# this looks like #idea but it's example output
```

## Fixed

### Table width miscalculates on narrow terminals

Resolved by clamping to the minimum column width.
