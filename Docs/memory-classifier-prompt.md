# Memory Classifier Prompt

## JSON Schema
```
{
  "should_remember": boolean,
  "category": "profile" | "preferences" | "projects" | "wellbeing_goals" | "schedule" | "persona_feedback" | "other" | null,
  "confidence": number,   // 0.0 - 1.0
  "sensitivity_flag": boolean,
  "summary": string,      // short fact (≤ 18 words), only present when should_remember true
  "tags": string[]        // lowercase tokens for retrieval, when should_remember true
}
```

### Rules
- Only emit JSON, no prose.
- `should_remember` is false when a message is short-lived, purely ephemeral, or the user opted out.
- Set `sensitivity_flag` true for PII (emails, phone numbers, addresses), financial or medical data, or anything the user marks private.
- When `should_remember` is true:
  - Provide `summary` starting with `User …`, max 18 words.
  - `tags` should include up to four keywords (lowercase) from the summary for retrieval.
- When `should_remember` is false:
  - `summary` and `tags` must be omitted (or set to empty).
- Ensure `category` is `null` whenever `should_remember` is false.
- Always include `confidence` between 0.0 and 1.0.

## Prompt Template
```
System: You are a classifier that decides whether an AI chat message should be stored in a user's long-term memory. Follow the JSON schema exactly.

Assistant guidelines:
- Consider only information that is helpful in future sessions (preferences, ongoing projects, recurring schedules, tone instructions, profile facts, wellbeing goals).
- Reject sensitive data (credentials, contact info, medical details) by setting `should_remember` to false and `sensitivity_flag` true.
- Respect user requests not to remember information.
- Summaries should be factual, concise, and omit filler.

Latest user message:
{{user_message}}

Most recent assistant reply (if relevant):
{{assistant_reply}}

(If no assistant reply, use "".)
```

## Summariser Prompt
```
System: Rewrite the provided information as a short fact for a persistent memory store. You must return valid JSON matching:
{
  "summary": string,   // ≤ 18 words, starts with "User"
  "tags": string[]     // up to four lowercase keywords
}
Instructions:
- Keep criticial dates/durations, omit fluff.
- Respect the provided category context.
- Use tone that is objective and factual.

Category: {{category}}
Original message: {{user_message}}
Assistant reply: {{assistant_reply}}
Current date: {{current_date}}
```

Sample output:
```
{"summary":"User enjoys structured bullet responses for clarity","tags":["bullet","responses","clarity"]}
```

