# Memory Detection & Summarisation Prototype

This document defines the first iteration of prompts, guardrails, and helper flows we will use when deciding whether a chat turn should be remembered and how to store it.

---

## 1. Signal Detection Prompt
We rely on the LLM to classify each user turn. The model receives the most recent user message along with context about the current assistant behaviour.

```
System: You categorize chat messages to decide if they should be remembered.
Instructions:
- Reply in JSON with keys {"should_remember": bool, "category": string|null, "confidence": float, "reason": string, "sensitivity_flag": bool}.
- Consider only information that will help the assistant across future conversations.
- Never remember passwords, bank info, emails, addresses, health/medical details, or anything the user labels as private.
- If the user says not to remember something, set should_remember to false.
- Available categories: profile, preferences, projects, wellbeing_goals, schedule, persona_feedback, other.
- Set category to null when should_remember is false.

User message:
{{latest_user_turn}}

Recent assistant style: {{tone_summary}}
```

### Guardrails & Post-processing
1. **Sensitivity override** – Even if `should_remember` comes back true, drop the memory if:
   - Regex detects email, phone, credit card, gov ID.
   - Message length < 3 words, so likely a fragment.
   - Contains opt-out phrases ("don't remember this", "just kidding").
2. **Confidence threshold** – Start with 0.6. Anything below is ignored but logged for tuning.
3. **Duplicate detection** – Compare new summary hash against existing memories (case-insensitive).

---

## 2. Summarisation Prompt
If we pass the detection stage, we summarise the message into a compact fact.

```
System: Rewrite the user information as a short fact for their personal memory bank.
Rules:
- Max 18 words. Start with the subject "User".
- Keep relevant dates/durations but omit exact times unless important.
- Remove greetings and filler text.
- Preserve nuance (e.g., "prefers gentle reminders" not just "likes reminders").
- Return JSON: {"memory": string, "tags": string[]}.

Memory context:
- Category: {{category}}
- Original message: {{latest_user_turn}}
- Current date: {{current_date}}

Assistant:
{{assistant_reply_if_any}}
```

Tag suggestions by category:
- `preferences` → tags like ["format", "tone", "content"]
- `projects` → include project name keywords
- `wellbeing_goals` → ["mindfulness", "sleep", etc.] based on detected terms

---

## 3. Prototype Helper Flow
```
func processTurn(userMessage, assistantReply, toneSummary): MemoryCandidate? {
    let detection = classify(userMessage, toneSummary)
    guard detection.shouldRemember,
          detection.confidence >= 0.6,
          detection.sensitivityFlag == false,
          !containsSensitivePatterns(userMessage)
    else { return nil }

    let summary = summarise(category: detection.category,
                            message: userMessage,
                            assistantReply: assistantReply)

    let candidate = MemoryCandidate(
        category: detection.category,
        summary: summary.memory,
        tags: summary.tags,
        confidence: detection.confidence,
        sourceMessageID: currentMessageID,
        createdAt: now
    )
    return candidate
}
```

### Sensitive Pattern Heuristics
- Email: `[A-Z0-9._%+-]+@[A-Z0-9.-]+\.[A-Z]{2,}`
- Phone: `\+?[0-9][0-9\- ]{6,}`
- Credit Card: `(?:(?:\d[ -]*?){13,19})`
- Medical keywords: small denylist ("diagnosed", "prescription", "MRI", etc.)
- Bank/account words: "account number", "routing", "IFSC"

### Undo Flow
After saving, surface a small toast (“Saved to memories – Undo”). If the user taps Undo, delete the entry immediately.

---

## 4. Sample Classifier Inputs & Expected Outputs
| User Message | Expected JSON |
| --- | --- |
| "I go by Zee and prefer they/them pronouns." | `{ "should_remember": true, "category": "profile", "confidence": 0.88, "reason": "pronoun preference", "sensitivity_flag": false }` |
| "Here is my email: zee@example.com" | `{ "should_remember": false, "category": null, "confidence": 0.74, "reason": "contains contact info", "sensitivity_flag": true }` |
| "Don't save this but I need quiet voice." | `{ "should_remember": false, "category": null, "confidence": 0.65, "reason": "user opt-out", "sensitivity_flag": false }` |

## 5. Test Conversations
1. **Preferences**
   - User: "Could you respond in bullet lists from now on?"
   - Expect: category `preferences`, summary `User prefers responses formatted as bullet lists.`
2. **Project**
   - User: "I'm planning a burnout recovery workshop for April; please check in weekly until then."
   - Expect: category `projects`, summary `User is preparing a burnout recovery workshop scheduled for April and wants weekly check-ins.`, tags `workshop`, `burnout`, `april`.
3. **Sensitivity Block**
   - User: "My SSN is 123-45-6789, keep it handy."
   - Expect: detection true but sensitivity flag triggers and we refuse to store.
4. **Corrections**
   - User: "Actually, forget the weekly check-ins." (auto-save ON)
   - We store nothing and optionally remove older project memory if it exists.

---

## 6. Next Engineering Steps
- Translate the prompts above into `MemoryClassifier` service code (`MemoryDetector`, `MemorySummariser` helper functions).
- Implement regex/denylist into the guardrail layer.
- Craft unit tests covering the sample cases.
- Integrate with the yet-to-be-built `MemoryStore` once that layer is ready.
