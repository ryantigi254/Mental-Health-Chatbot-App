# Mental Health Chatbot App (Based on OLMoE.swift)

> This app is an on-device AI experiment built on top of [AllenAI's OLMoE.swift](https://github.com/allenai/OLMoE.swift). All inference and memory storage stay on your hardware—no cloud calls, no telemetry.

## Overview
- **Completely local model** powered by OLMoE so every token is generated offline.
- **Memory-aware conversations**: the assistant can recall preferences (pronouns, tone, formatting, projects) using the new atomic memory pipeline.
- **Privacy-first design** inspired by my course work—no third-party services required.

## Origins & Related Work
This project evolved from the earlier [UniMind-Chatbot-Legacy-Approach](https://github.com/ryantigi254/UniMind-Chatbot-Legacy-Approach.git) exploration. I wanted a native Swift experience that mirrors modern assistants while keeping data on-device. The repo keeps most of OLMoE.swift intact, layering on:
- a mental-health themed UX,
- memory storage with fine-grained heuristics,
- settings and manual controls suitable for a study environment.

## Project Motivation
- **Local-first**: run the assistant in airplane mode without sacrificing privacy.
- **Learning exercise**: understand Apple’s SwiftUI + actor concurrency, model integration, and prompt engineering in a production-scale code base.
- **Team compromise**: my course group moved to a simple web demo; this side project kept my OO+native goals alive.

## Limitations
- No paid Apple Developer account, so certain entitlements (push, TestFlight, etc.) are intentionally out of scope.
- This is a prototype—treat responses as educational, not clinical advice.

---

## Getting Started
1. **Clone the repo**
   ```bash
   git clone git@github.com:ryantigi254/Mental-Health-Chatbot-App.git
   cd Mental-Health-Chatbot-App
   ```
2. **Open the Xcode project**
   - Launch `OLMoE.swift/OLMoE.swift.xcodeproj` in Xcode.
   - Debug/Release configurations already point to `BuildConfig/build.xcconfig`.
3. **Configure signing**
   - In Xcode ▸ Targets ▸ *OLMoE.swift* ▸ *Signing & Capabilities*, enable *Automatically manage signing* and choose your development team. Update the bundle identifier if necessary.
4. **Build & run**
   - Select any iOS 17.5+ simulator (e.g. iPhone 15 Pro) or a device.
   - `⌘R` to launch. The first run downloads the model weights and stores them locally.

### Using the App
1. Launch the *Ai2 OLMoE* app.
2. Download the model when prompted; afterwards everything works offline.
3. Chat as normal. The assistant now recognises statements like “Call me Zee, use they/them pronouns, and stick to bullet replies” and splits them into separate memories.
4. Visit **Settings ▸ Memories** to browse, delete, or add entries manually.

### Manual QA Aide
- For day-to-day regression checks, see `Docs/memory-testing-checklist.md`. New entries cover fragment splitting, guardrails, and category-weighted retrieval.

---

## Using the Core Model Outside the App
You can still experiment with the OLMoE checkpoints via Hugging Face:

```python
from transformers import OlmoeForCausalLM, AutoTokenizer
import torch

device = "cuda" if torch.cuda.is_available() else "cpu"
model = OlmoeForCausalLM.from_pretrained("allenai/OLMoE-1B-7B-0125").to(device)
tokenizer = AutoTokenizer.from_pretrained("allenai/OLMoE-1B-7B-0125")
inputs = tokenizer("Bitcoin is", return_tensors="pt").to(device)
out = model.generate(**inputs, max_length=64)
print(tokenizer.decode(out[0]))
```

---

## Open Source Dependencies
All licenses are MIT:
- [LlamaCPP](https://github.com/ggerganov/llama.cpp) — ggml authors (2023–2024)
- [ggml](https://github.com/ggerganov/ggml) — ggml authors (2023–2024)
- [MarkdownUI](https://github.com/gonzalezreal/swift-markdown-ui) — Guillermo Gonzalez (2020)

See each repository for details.

---

## References (Harvard Style)
- Allen Institute for AI (2023) *On-Device AI*. Available at: <https://allenai.org/on-device> (Accessed 26 March 2025).
- Allen Institute for AI (2023) *OLMoE.swift GitHub Repository*. Available at: <https://github.com/allenai/OLMoE.swift> (Accessed 26 March 2025).
- ryantigi254 (2025) *UniMind-Chatbot-Legacy-Approach*. Available at: <https://github.com/ryantigi254/UniMind-Chatbot-Legacy-Approach.git> (Accessed 26 March 2025).
- ryantigi254 (2025) *UniMind Web Client* hosted at [https://github.com/ryantigi254/UniMind](https://github.com/ryantigi254/UniMind-Chatbot-Web-App.git) integrates the conversation experience, authentication, and personalisation controls.
- ryantigi254 (2025) *AI Project Data Cleaning*. Available at: <https://github.com/ryantigi254/AI_project_data_cleaning> (Accessed 13 October 2025).


---

Enjoy hacking on a fully local, privacy-friendly assistant!
