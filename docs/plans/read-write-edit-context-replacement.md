# Plan: Read/Edit/Write Context Replacement

## Goal

Keep file context in the agent chat window accurate and compact by ensuring rereads replace older reads, and write/edit tool outputs are replaced with a fresh full-file read after the file mutation completes.

## Background

Read, edit, and write tools can currently leave stale or redundant tool-result blocks in conversation history. This is especially noisy for files that are repeatedly inspected and then modified. The desired model is:

- a file reread scrubs older read blocks for that same file from visible context, and
- a completed file mutation does not remain as a long-lived edit/write result block; instead, it is followed by and replaced by an automatic full-file read of the resulting file.

This gives the model one authoritative, current view of each touched file.

## Desired Behavior

1. When the agent reads a file, store only the newest complete read block for that file in the visible/model context.
2. Any reread of the same file removes or supersedes all older read blocks for that file.
3. When the agent edits a file, show the edit result transiently if needed, then automatically read the whole edited file after the edit completes successfully.
4. When the agent writes a file, show the write result transiently if needed, then automatically read the whole written file after the write completes successfully.
5. After the automatic post-mutation read, the long-lived context should contain the read block for the final file contents, not the edit/write result payload.
6. There should be at most one retained file-content block per normalized absolute file path.
7. The retained block should always represent the newest known state of the file, including post-edit and post-write state.

## Replacement Rules

- Key all file-content and file-mutation blocks by normalized absolute file path.
- On read completion:
  - replace older read blocks for the same file;
  - replace older post-edit/post-write read blocks for the same file;
  - preserve only the newest full-file content or newest read-status/error block.
- On successful edit/write completion:
  - mark the edit/write tool result as transient or non-retained;
  - immediately enqueue an automatic full-file read of the affected file;
  - retain the automatic read result as the canonical block for that file.
- On failed edit/write completion:
  - retain a concise latest failure/status block if useful;
  - do not replace the last known good file-content block unless the file is successfully reread or an explicit unreadable/deleted status is produced.
- On file deletion or unreadable state after mutation:
  - replace older content blocks with a latest status/error block for that path.

## Tool-Specific Behavior

### Read Tool

- Prefer whole-file reads for context retention.
- If the UI/tool supports partial reads for usability, do not retain partial reads as canonical file context.
- A later full read should scrub all older partial and full reads for the same file.

### Edit Tool

- Execute the edit normally.
- After success, automatically perform a full read of the edited file.
- Do not keep the raw edit diff/result as persistent model context once the post-edit read is available.
- If multiple files are edited in one tool call, perform and retain one post-edit read per file.

### Write Tool

- Execute the write normally.
- After success, automatically perform a full read of the written file.
- Do not keep the raw write payload as persistent model context once the post-write read is available.
- For newly-created files, the automatic read becomes the first canonical file-content block.

## Context Lifecycle

1. Tool call starts and may be visible in the transcript.
2. Tool call completes.
3. If the tool is read, normalize the result into the canonical per-file context block.
4. If the tool is edit/write and succeeds, trigger a full-file reread.
5. Replace the retained mutation result with the reread result.
6. Before rendering or sending context to the model, collapse by file path and keep only the newest canonical block.

## Implementation Notes

- Add metadata to file-related blocks, for example:
  - `kind`: `file-read`, `file-mutation`, `file-status`
  - `path`: normalized absolute path
  - `operation`: `read`, `edit`, `write`, `auto-post-edit-read`, `auto-post-write-read`
  - `mtime` or completion timestamp
  - `retention`: `canonical` or `transient`
- The automatic post-edit/post-write read should be represented clearly in the UI so users understand why the file was reread.
- The context-normalization pass should run after read completion, after edit/write completion, and before model payload construction.
- If an edit/write touches a very large file, apply the same truncation or size policy as normal reads, but still make the resulting read/status block canonical.

## Open Questions

- Should automatic post-edit/write reads be suppressible for very large files or binary files?
- Should the UI visibly remove the edit/write result immediately, or keep it collapsed while excluding it from model context?
- How should automatic rereads be batched when one operation modifies many files?
