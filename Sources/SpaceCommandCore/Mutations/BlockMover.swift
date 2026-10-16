/// Completes or reopens a header-report item by moving its block (the
/// `###` heading and its body) to the end of the first closed section
/// (`## Fixed`, `## Done`, ...) or open section (`## Open`).
///
/// Only the lines around the block change: one blank line separates it from
/// its neighbours, and a lone placeholder in the target section (`_None._`)
/// is replaced by it. With no target section, `## Fixed` is added at the
/// end of the file, or `## Open` after the title.
enum BlockMover {
    static func move(_ item: Item, toClosed: Bool, in text: TextLines) -> Result<Edit, Refusal> {
        guard let block = item.block else { return .failure(.notApplicable("It isn't a block.")) }
        if item.isDone == toClosed {
            return .failure(.notApplicable(toClosed ? "Already done." : "Already open."))
        }

        var lines = text.lines
        let eol = text.newline
        let wasUnterminated = !text.endsWithNewline
        func blank() -> TextLines.Line { TextLines.Line("", terminator: eol) }
        func isBlank(_ index: Int) -> Bool { lines[index].content.allSatisfy(\.isWhitespace) }

        // The block without its trailing blank lines.
        var contentEnd = block.upperBound
        while contentEnd > block.lowerBound + 1, isBlank(contentEnd - 1) { contentEnd -= 1 }
        var moved = Array(lines[block.lowerBound..<contentEnd])
        for index in moved.indices where moved[index].terminator.isEmpty {
            moved[index].terminator = eol
        }

        // Take it out. Its trailing blanks go too when a blank line already
        // sits above it, so the gap doesn't double.
        let precededByBlank = block.lowerBound > 0 && isBlank(block.lowerBound - 1)
        var removeFrom = block.lowerBound
        if block.upperBound == lines.count {
            // At the end of the file, the blanks above it would be left trailing.
            while removeFrom > 0, isBlank(removeFrom - 1) { removeFrom -= 1 }
        }
        lines.removeSubrange(removeFrom..<(precededByBlank ? block.upperBound : contentEnd))

        let document = MarkdownDocument(lines: lines.map(\.content))
        let target = document.lines.first { line in
            guard line.isBody, let heading = line.heading, heading.level == 2 else { return false }
            return SectionStatus.sectionStatus(heading.text) == toClosed
        }

        let insertedAt: Int
        if let target {
            var end = target.index + 1
            while end < document.count, (document[end].heading?.level ?? 3) > 2 { end += 1 }
            let body = ((target.index + 1)..<end).filter { !isBlank($0) }
            if body.count == 1, isPlaceholder(lines[body[0]].content) {
                insertedAt = body[0]
                lines.replaceSubrange(body[0]..<(body[0] + 1), with: moved)
            } else {
                let last = body.last ?? target.index
                insertedAt = last + 2
                var insertion = [blank()] + moved
                if last + 1 < lines.count, !isBlank(last + 1) { insertion.append(blank()) }
                lines.insert(contentsOf: insertion, at: last + 1)
            }
        } else if toClosed {
            while let last = lines.indices.last, isBlank(last) { lines.removeLast() }
            if let last = lines.indices.last, lines[last].terminator.isEmpty { lines[last].terminator = eol }
            let heading = TextLines.Line("## Fixed", terminator: eol)
            let prefix = lines.isEmpty ? [heading, blank()] : [blank(), heading, blank()]
            insertedAt = lines.count + prefix.count
            lines.append(contentsOf: prefix + moved)
        } else {
            var at = 0
            if let first = document.lines.first, first.heading?.level == 1 {
                at = 1
                while at < lines.count, isBlank(at) { at += 1 }
            }
            let section = [TextLines.Line("## Open", terminator: eol), blank()]
            insertedAt = at + section.count
            lines.insert(contentsOf: section + moved + [blank()], at: at)
        }

        var result = text
        result.lines = lines
        if let last = result.lines.indices.last {
            for index in result.lines.indices.dropLast() where result.lines[index].terminator.isEmpty {
                result.lines[index].terminator = eol
            }
            result.lines[last].terminator = wasUnterminated ? "" : (result.lines[last].terminator.isEmpty ? eol : result.lines[last].terminator)
        }
        return .success(Edit(text: result.text, line: insertedAt))
    }

    /// `_None._`, `_None yet._`, `*Nothing here*`: a line that's only italics.
    static func isPlaceholder(_ text: String) -> Bool {
        text.trimmingWhitespace().wholeMatch(of: /([_*])[^_*]+\1/) != nil
    }
}
