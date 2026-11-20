# Copilot Instructions

## Work queue continuity

- For every new user message, including queued messages, make the first workspace action an append to `../WORK_QUEUE.md` before running commands or editing application code.
- Record the complete message verbatim as one or more unchecked `[ ]` checklist items, preserving its wording and requested order. If it contains credentials, tokens, private keys, or other sensitive values, redact those values rather than writing them to a tracked file.
- Immediately after recording the message, read the work queue and identify earlier unchecked items. Resume those items in their original order before starting the new request.
- Keep the queue current. Mark an item `[x]` only after its requested behavior is implemented and verified; include a brief result or test note.
- When the queued work is complete, commit the scoped changes if requested. Stage only files belonging to the completed work, preserve unrelated user changes, and never commit secrets. If safe scope separation is not possible, leave unrelated changes untouched and explain why the commit was not made.
