# Memory Feature – Testing Checklist

## Functional Scenarios
- [ ] Memory enabled + auto-save on: user states preference -> verify entry saved and visible in Settings ▸ Saved Memories.
- [ ] Memory disabled: same message should not create a memory.
- [ ] Auto-save off: ensure banner appears in Chats tab and no new memories are created.
- [ ] Manual clear (Settings ▸ Reset): removes all memories and resets toggles to defaults.
- [ ] Search filtering in Saved Memories view returns relevant entries.
- [ ] Deleting an individual memory removes it from the list immediately.
- [ ] Memory highlights (Chats tab) show up to 3 recent items.
- [ ] Long-press user bubble ▸ "Save to Memories" persists the snippet, shows toast, and surfaces in Saved Memories.
- [ ] When a memory exists for a message, context menu flips to "Remove from Memories" and the toast confirms removal.
- [ ] Toast "Undo" reverses the last manual save/remove action (verify both directions).
- [ ] Auto-saved memories surface the same toast + undo affordance immediately after a turn.
- [ ] Saved Memories ellipsis menu exposes "Add Memory" (launches sheet) and "Delete All" (respects confirmation).
- [ ] With `MEMORY_CLASSIFIER_URL` populated, verify the prompt-driven detector stores the JSON response result (forced responses via mock server are acceptable).
- [ ] When `MEMORY_CLASSIFIER_URL` is blank/unreachable, heuristic fallback still captures the expected cases.
- [ ] Mixed profile message (e.g. "I go by Zee, use they/them pronouns, please reply in bullets") produces **three** memories (name, pronouns, format) with distinct rows and undo removes/restores each fragment independently.
- [ ] Preference-only message outranks low-weight facts during the next turn (inspect injected prompt ordering).
- [ ] Opt-out phrase (“don’t remember this…”) or sensitive snippet (email/phone) yields **zero** stored memories even when other facts are present in the same sentence.

## Guardrails
- [ ] Email/phone/financial data does **not** get saved when memory on.
- [ ] "Don't remember this" opt-out respected.
- [ ] Short fragments (<3 words) ignored.
- [ ] Stale memories (older than 90 days) pruned by nightly job (manual trigger for now).
- [ ] Pronoun heuristics only capture recognised tokens (he/she/they/etc.) and ignore unrelated words following “pronouns”.

## Chat Integration
- [ ] After storing a preference, run a new chat turn and confirm conversation pipeline fetches highlights for the prompt (inspect prompt builder logs or instrument the LLM call).
- [ ] Verify memoryService respects settings toggles when toggled mid-session.
- [ ] Confirm that disabling memories hides context-menu save affordances but still allows removal of existing saved snippets.
- [ ] Confirm “always inject” items (pronouns, persona feedback) appear at the top of the prompt even when limit is exceeded.
- [ ] Validate that ranking reflects category weighting by logging scores (preferences > projects when tokens overlap).

## Performance & Stability
- [ ] Load/Save operations succeed with corrupted JSON (should reset store gracefully).
- [ ] Cap at 50 entries: add >50 and confirm eviction order (pinned higher priority, then confidence).
- [ ] Undo flow (manual + auto actions) removes/restores memories promptly and does not leave duplicate entries.
- [ ] Profiling pass: storing a multi-fragment message does not noticeably degrade UI responsiveness (measure main-thread blocking with Instruments if available).

## Manual QA Notes
- [ ] Record any misclassified memory candidates for tuning the prompt/classifier.
- [ ] Validate multi-language inputs (if supporting).
- [ ] Confirm UI copy around privacy toggles is clear and translated where needed.
- [ ] Capture screenshots of Saved Memories after multi-fragment saves to document expected formatting.
