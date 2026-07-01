# Plan: Single Up-to-Date Read Blocks

## Goal

Automatically keep injected folder/file context and read-tool results current in the agent chat window while ensuring there is only ever one visible read-tool block per file: the most recent, complete version.

## Background

User messages may include tagged folders or files whose contents should be injected into the conversation. The agent may also later read files with the read tool. Today, repeated reads can leave multiple stale read blocks in the chat history. This plan proposes replacing stale read blocks instead of appending duplicate ones.

## Desired Behavior

1. When a user message tags a folder, expand the tag into the folder contents according to existing project rules.
2. When a user message tags a file, inject that file's full contents.
3. When the agent reads a file, always read the whole file, not a partial range.
4. If the file has already been read or injected in the current chat window, replace the previous block for that file with the new full-file block.
5. There should only ever be one read/injected-content block per file in the agent's visible chat context.
6. The retained block should always be the newest known version of the file.

## Replacement Rules

- Key read blocks by normalized absolute file path.
- On a new full-file read, remove or supersede any older block with the same file key.
- On tagged-folder injection, apply the same replacement behavior to every injected file.
- If a file is deleted or becomes unreadable, preserve an explicit latest error/read-status block for that file and replace older successful content blocks.
- Do not keep partial read ranges in chat history; subsequent reads should replace them with the complete file content.

## Cache Impact

This may bust prompt or context caching because historical read blocks are rewritten. That is acceptable because file reads and tagged-folder injections should not happen frequently enough for the cache cost to matter.

## Implementation Notes

- Add a chat-context normalization pass after user-message expansion and after read-tool completion.
- Track content blocks with metadata such as `kind`, `path`, `mtime`, and `source` (`tagged-folder`, `tagged-file`, or `read-tool`).
- Before rendering or sending context to the model, collapse blocks by file path and keep only the most recent block.
- Prefer whole-file reads by default in the read tool path, even when the UI previously requested a partial read.
- Ensure replacement updates the agent chat window, not just the hidden model payload, so users do not see stale duplicate reads.

## Open Questions

- Should very large files have a maximum size guard, or should they still always replace prior blocks with a truncation notice?
- Should binary/image files use the same single-block replacement rule?
- Should folder injections include a manifest block, or only individual per-file blocks?
