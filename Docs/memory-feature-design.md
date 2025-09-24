# Memory Feature – Requirements & Design

## Goals
- Give the assistant lightweight, persistent awareness of long-lived user facts (preferences, projects, tone cues) without retaining sensitive data.
- Keep storage totally on-device for now with a clear path to migrate to another persistence layer later.
- Offer transparent controls so users can disable memory, inspect items, and delete anything at any time.

---

## 1. Information Taxonomy

### 1.1 Memory Categories (what we do want to keep)
| Category | Examples | Notes |
| --- | --- | --- |
| `profile` | Preferred name, pronouns, time zone | Small set of facts that personalise replies. |
| `preferences` | “I like structured bullet answers”, content themes, modality preferences (audio vs text) | Useful for tone/formatting hints. |
| `projects` | “I’m preparing for a psychology exam next month”, “Planning a wellness retreat” | Include target dates if present. |
| `wellbeing_goals` | Meditation streaks, coping strategies that work, therapist guidance (non-sensitive) | Must exclude medical diagnoses or explicit treatment history. |
| `schedule` | Recurring check-in times, reminders (“Ping me Saturday mornings about journaling”) | Use cautiously—should be opt-in. |
| `persona_feedback` | “Please be more enthusiastic”, “Use a calm voice” | Helps shape future tone. |
| `integration_state` | Optional flags for connected wearables/apps in future phases | Placeholder for later phases. |

### 1.2 Information to **always ignore**
- PII: legal names (unless user explicitly prefers a nickname), addresses, phone numbers, emails, IDs, social handles.
- Financial or medical specifics, prescriptions, diagnoses, insurance data.
- Passwords, auth codes, API keys.
- Sensitive demographic attributes (race, religion, sexual orientation) unless user explicitly opts in and we have a compliant workflow (out-of-scope now).
- Anything labelled as “just for now” or a one-off instruction.

### 1.3 Guardrails & Heuristics
- Run a dedicated classifier that outputs `(should_remember, category, sensitivity_flag, confidence)`.
- Only allow storage if `should_remember == true`, `sensitivity_flag == false`, and the summary has ≥ 3 words.
- Maintain a denylist of regex patterns (email, phone, card numbers).
- Apply temporal sanity checks: ignore items with inconsistent or obviously outdated timestamps (e.g., events in the past).

---

## 2. Storage Model

### 2.1 Data Shape
```swift
struct MemoryItem: Identifiable, Codable {
    let id: UUID
    var category: MemoryCategory
    var summary: String           // e.g. "User prefers bullet-point answers"
    var sourceMessageID: UUID?    // chat message id if available
    var createdAt: Date
    var lastAccessedAt: Date
    var confidence: Double        // 0.0 – 1.0 from classifier
    var tags: [String]            // free-form terms for search
}
```

`MemoryCategory` mirrors the table above. Sensitive items are never persisted; if the classifier flags one, we just drop it and optionally log a redacted telemetry event for future tuning.

### 2.2 Persistence Strategy (v1)
- Store in a dedicated JSON file under the app’s documents directory (e.g. `memory-store.json`).
- Use an actor-backed `MemoryStore` to keep reads/writes serialised and to handle caching in memory.
- Keep a hard cap of **50 memories**; when inserting beyond the cap, evict the lowest-confidence + oldest entries.
- Provide `export()`/`import()` hooks so we can later swap in SQLite/Core Data or a remote store without rewriting the high-level API.

### 2.3 APIs
```swift
actor MemoryStore {
    func load() async throws
    func allMemories() -> [MemoryItem]
    func upsert(_ item: MemoryItem)
    func delete(id: UUID)
    func deleteAll()
    func markAccessed(id: UUID)
    func search(query: String) -> [MemoryItem]
}
```

Cleanup helpers:
- Nightly prune job to remove duplicates (same summary/category) and entries untouched for > 90 days.
- Optionally downgrade confidence when the model says “I don’t remember” or user corrects the fact.

---

## 3. UX Surface

### 3.1 Settings & Controls
- **Memory toggle** (already added): enables/disables both detection and retrieval.
- **Auto-save toggle** (already added): when off, the detection pipeline still runs but nothing is persisted automatically.
- **Tone & personality pickers**: feed into prompt conditioning (already present in Settings).
- **Manual clear** button: flushes the memory store and resets defaults.
- **Banner in Chats**: alert the user when auto-save is off (“Auto-save is off. Turn it on in Settings to capture new chats automatically.” — already added).
- **In-chat context menu**: long-pressing a user bubble exposes *Save to Memories* (when enabled) or *Remove from Memories* when an item already exists; both surface lightweight toasts with an undo affordance.
- **Saved Memories actions**: a three-dot menu in `MemoryListView` lets the user add a memory manually or clear all saved items without leaving the screen.

### 3.2 Saved Memories Screen
- Accessible from Settings (`Settings ▸ Memories`).
- List of `MemoryItem` grouped by category; each row shows summary, last updated date, and a delete action.
- Detail sheet for editing custom title/notes (thin wrapper over existing ConversationDetailView patterns).
- Search bar for filtering by summary/tags.

### 3.3 Privacy Messaging
- Inline copy near the toggle: “Memories are stored only on this device. We’ll ignore passwords, financial or medical details.”
- Confirmation dialog when clearing memories clarifies that conversations remain untouched (unless the user clears chats separately).
- Automatic and manual saves now share the same toast + **Undo** affordance, so users can immediately revert any new memory the detector stores.

---

## 4. Next Actions
1. Swap the heuristic detector for the prompt-driven classifier/summariser pipeline (wire to real LLM backend).
2. Iterate on retrieval scoring (currently token overlap on summary + tags) and consider embeddings when the store grows.
3. Surface an undo history/queue inside Saved Memories for better transparency.
4. Write integration tests for memory on/off permutations plus manual deletion/workflow coverage.
5. Investigate UI affordances for editing summaries or reclassifying categories inside Saved Memories.

### 4.1 Integration Notes
- `MEMORY_CLASSIFIER_URL` in `Info.plist` (or `.xcconfig`) enables the prompt-driven detector. Leave it blank to fall back to the heuristic detector.
- Requests POST the JSON payload defined in `Docs/memory-classifier-prompt.md` and expect the same schema in the response.

Once these foundations are in place we can iterate on smarter summarisation, richer categories, and cross-session analytics.

---

## 5. Atomic Memory Templates (v1)

### 5.1 Target Fact Types
- **Profile:** preferred name, pronouns.
- **Preferences:** formatting/tone expectations (bullet replies, concise answers, etc.).
- **Persona feedback:** instructions about voice/energy level.
- **Projects:** ongoing efforts with optional target dates.
- **Schedule:** recurring reminders or check-ins.

### 5.2 Canonical Sentence Templates
| Category | Template | Tag Seeds |
| --- | --- | --- |
| profile | `User name is {nickname}.` | `name`, nickname token |
| profile | `User pronouns are {pronouns}.` | `pronouns`, each pronoun token |
| preferences | `User prefers replies formatted as {format}.` | `preference`, format token |
| preferences | `User enjoys content about {topic}.` | `preference`, topic token |
| persona_feedback | `User wants the assistant to sound {tone_phrase}.` | `tone`, tone_phrase token |
| projects | `User is working on {project} {time_hint}.` | `project`, project tokens |
| schedule | `User requests reminders {schedule_phrase}.` | `schedule`, schedule tokens |

> Templates output complete sentences so the UI looks deliberate and we avoid duplicated clauses when multiple facts are stored. `{time_hint}` and `{schedule_phrase}` are optional snippets (“by April”, “every Saturday”).

### 5.3 Metadata Propagation
- All split facts inherit:
  - `sourceMessageID` (if present) so undo/delete can point back to the originating turn.
  - `createdAt` / `updatedAt` timestamps (split on the same clock tick).
  - `confidence` (shared from the classifier or heuristic signal).
  - A shared `batchID` (new field) can track that several memories came from one message if we need grouped undo later. For now, store this only in-memory on the toast payload.
- Tags are generated per template (Table above) and merged with any classifier-provided tags before deduping.

### 5.4 Splitting Heuristic (Low-Complexity Path)
- Extend `MemoryPipeline` to return a collection of `DetectedFact` structs (`category`, `template`, `data` map).
- `MemoryService.processTurn` fans out each `DetectedFact` into a `MemoryItem` using the template table, applies dedupe (case-insensitive compare on the final sentence), and adds the items one by one.
- If the classifier already delivered multiple facts (e.g. via a future JSON schema), treat them the same way—this fan-out layer sits after any detector so we can swap in a smarter classifier later without changing storage/UI code.

This keeps complexity low today while giving us a predictable shape for future weighting, pinning, or summariser upgrades.
