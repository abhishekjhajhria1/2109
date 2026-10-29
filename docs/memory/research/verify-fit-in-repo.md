# Adversarial check of the "fit-in-repo" report

I opened every repo citation in `/home/user/2109` and re-fetched the main external sources on 20 Oct 2026. Most of the report holds up. The errors are small, but a few of them change the design.

## A. Claims that are WRONG or UNSUPPORTED

1. **"EmbeddingGemma: UNCONFIRMED: its licence."** This can now be answered. On Hugging Face the model card carries `License: gemma`, and you must "review and agree to Google's usage license", which is the Gemma Terms of Use and not Apache 2.0 (https://huggingface.co/google/embeddinggemma-300m). So the embeddings model comes under the custom Gemma terms even if Gemma 4 is Apache. ADR 3 and ADR 4 need to treat that as a fact.

2. **"UNCONFIRMED: Gemma 4 moved to Apache 2.0. Only secondary sources say so."** There is a near-primary source. The legal sidebar of Google's own Gemma 4 docs has a "Gemma 4 license" link that points to `ai.google.dev/gemma/apache_2`, a page holding the full Apache License 2.0 text (https://ai.google.dev/gemma/docs/core, https://ai.google.dev/gemma/apache_2). The same sidebar also links `/gemma/terms`, the Gemma Terms of Use. The weights' own licence file was not opened. Downgrade the claim to "Google's docs link Gemma 4 to Apache 2.0; check the weights' licence file".

3. **"The existing `answer`/`drafts`/`check` path then reads the result."** This is wrong as written. `brain_wire::ai::answer(session, purpose, dialect, status: u16, body)` (`crates/wire/src/ai.rs:625-640`) needs a provider dialect (`anthropic` or `openai`) and an HTTP status and JSON body. Output from ML Kit or LiteRT is neither. A local engine needs a new reader, or a third "local" dialect, which is new wire, FFI and WASM surface. It is not a reuse.

4. **"The rule … was proven by ADR-0090: a kept draft goes through `card_created_op` … (`ai.rs:459-465`)."** The comment at those lines cites "Rule 4 in `AGENTS.md`, and ADR-0070 section 3", not ADR-0090. ADR-0090 is cited at `:439` for the four-draft cap. ADR-0090 §3 "Drafts, never cards" (`docs/adr/0090-…md:77-83`) does support the behaviour. The `:459-465` citation does not.

5. **"WASM exports are `aiExplain` and the others at `crates/wasm/src/lib.rs:526-574`."** That range has only four of them: `aiExplain`, `aiCaptureNote`, `aiDraftCards` and `aiDrafts`. The others are elsewhere: `aiAnswer` at `:641-642`, and `aiCheck`, `aiProviders` and `aiCallMadeOp` at `:1103-1116`.

6. **Owner-asked tasks marked "Core only" by citing "learner-model skill `:136-145`".** Those lines are the I-31, I-33 and I-32 bullets, not a rule about scheduling. The relevant text is `:147-153` ("whether counting would do it … Not when it is a threshold"). ADR-0017 is the right citation for scheduling.

7. **"`AiCallMade` … meters spend (`op.rs:705-718`, ADR-0030)."** The op is at `op.rs:709-718`. Its doc comment ties metering to "the op log rather than a separate ledger"; the metering design is in ADR-0004 and ADR-0030 (`docs/adr/0030-…md:24,49,114`), so ADR-0030 is acceptable. The variant is at `:709`, not `:705`.

8. **Line drift in plan citations:**
   - The S25 device test is at `plan:1504`, not `:1503`.
   - "Reading every screenshot without a tap" is at `:1837`, not `:1838`.
   - Step 24 is at `:745`, which is correct.

## B. Right, but needing a caveat

- **The ML Kit GenAI device lists are accurate as of today**, re-checked at https://developers.google.com/ml-kit/genai:
  - Prompt API on Samsung: nano-v2 = Z Fold7 and Z TriFold; nano-v3 = S26, S26+ and S26 Ultra; nano-v4 = Z Flip8, Z Fold8 and **Fold8 Ultra**. The report leaves out the Fold8 Ultra.
  - Pixel 9 and 10 are on nano-v3, Pixel 11 on nano-v4.
  - The S25 is listed for Summarization and Image description and not for Prompt.
  - No Galaxy A or M series phone appears anywhere.
  - These lists change. Pin the date in the ADR, as the plan already says (`plan:1786-1788`).
- **"Never trigger it with a first inference, which the API would otherwise do on its own."** Correct: "the first inference request will also trigger the feature to be downloaded" (https://developers.google.com/ml-kit/genai/summarization/android). So code that calls `summarize()` while the status is `DOWNLOADABLE` silently starts a download. `Model.kt` must gate every call on `checkFeatureStatus()`.
- **The token limits are tighter than the core's fences.** Nano Summarization and Prompt take "under 4000 tokens". The core's `FENCE_LIMIT` is 16,000 characters, "roughly four thousand tokens" (`crates/core/src/brief.rs:110-117`). One full fence plus the system prompt plus the brief is over Nano's limit. A local `Ask` needs a smaller fence budget for each engine. The report never says so.
- **`ADR-0137`, `ADR-0129` and `ADR-0120` do not exist yet.** `docs/adr/` ends at 0117. The plan only reserves these numbers (`plan:919,1485,1512`). "Amended against the official page" means "write it correctly the first time", not supersede, since ADRs are immutable.
- **`facts.rs` and `model.dart`/`Model.kt` do not exist yet.** The §3.2 table treats `facts.rs` as the "Core only" engine for facts. That is the M33 plan, not code (`ls crates/core/src/` has `dates.rs` and `intentions.rs` but no `facts.rs`).
- **The titles row (`NoteTitled`) works only for screenshots, which are notes.** A shared link or saved page is a `CaptureSaved` capture (`app/lib/sheets/kept.dart:31-35`), and `op.rs` has no op to retitle a capture (only `CaptureSaved`, `CaptureTriaged` and `CaptureRead`). A suggested title or summary for a saved page has no existing op to land on. So the claim that it "removes the need for plan step 24" holds for screenshots only. A schema widening may still be needed for pages.
- **"`Confirmed` only comes from Keep or an edit (`brief.rs:604-617`)."** That is a convention, not something the types enforce. `Confirmed { pub card: Option<CardId> }` has a public field and no private one, so any code in the core can build one. Unforgeability holds only at the FFI and WASM boundary, by surface discipline.
- **"`brain_bg.wasm` is 1.76 MB" (`extension/vendor/brain/`).** The size is true locally (1,764,705 bytes). But that directory is git-ignored (`.gitignore` is `*`), so this is a local build artifact and not a committed fact. The `libbrain.so` sizes are committed: arm64 2,707,728 bytes, and x86_64 3.56 MB, which the report did not mention.
- **I-52 is stale and the report repeats it unchecked.** I-52 (`docs/invariants.md:66`) says "the six `brain_ai_*` exports". There are eight: `providers`, `check`, `explain`, `capture_note`, `answer`, `call_made_op`, `draft_cards` and `drafts` (`crates/ffi/src/lib.rs:3235-3502`). A new `brain_ai_local` should fix that sentence in the same change.
- **"Ask over notes is chatbot-shaped, so the M06 report stays required."** That is a judgement. Play's in-scope class is "text-to-text chatbot apps where the AI chat is a central feature". Out of scope are summarization-only apps and "productivity apps that use AI to improve an existing feature" (https://support.google.com/googleplay/android-developer/answer/14094294). On-device titles and summaries probably fall in the exempt class. Ask is arguable. Keeping M06 is the safe call, but say it is a judgement. The reporting requirement itself is confirmed: users report "without needing to exit the app" (https://support.google.com/googleplay/android-developer/answer/13985936).
- **ADR-0004 "must be superseded".** It is right, but `DECISIONS.md:87-88` and `:270` also state "Hosted API … Not self-hosted" and must change in the same change. The report only names `learner-model/SKILL.md:126` and `search.rs:13-17`. Also, `search.rs:16` says vector search belongs beside BM25 via **`pgvector`**, which is server-side. The report's on-device embedding index replaces that plan, and should say so.
- **The Whisper gap is confirmed** (`Ears.kt:323-371` is a plain `HttpURLConnection`; no metered check anywhere in `Ears.kt`, `ears.dart` or `listen.dart`; one tap at `listen.dart:175` starts the download). Two caveats:
  - The size is printed on each row before the tap (`listen.dart:170-172`).
  - `ears.dart:118-123` already admits "possibly on mobile data".
  - The 574 MB `large-v3-turbo` is not in ADR-0072's table, which lists three models at `:58-62`. The code comment says it "has not been run on a phone" (`ears.dart:92-101`).
- **LiteRT-LM bindings are only partly listed** (https://developers.google.com/edge/litert-lm/overview). Python is also stable. **Swift is an early preview**, which matters for iOS (M28). **Flutter has a community `flutter_gemma` package**, which is an alternative to `Model.kt` that the report ignores. The page benchmarks only flagships (Pixel 11 Pro, S24, S25 and S26 Ultra), so the "mid-range UNCONFIRMED" flag is right.
- **Chrome built-in AI** (https://developer.chrome.com/docs/ai/get-started) has more conditions than the report gives:
  - It needs an **unmetered connection** for the first model download.
  - The APIs are a mix of stable, origin-trial and Early Preview, and an origin-trial API in an extension needs the extension registered for that trial.
  - The report omits all of this.
- **Apple** (https://developer.apple.com/apple-intelligence/): the page now says the Foundation Models framework accepts "any model provider with a Swift package conforming to the Language Model protocol". Apps in the Small Business Program with under 2M downloads get Private Cloud Compute "at no cloud API cost". Both bear on the iOS engine ladder and the hosted tier. The OS floor and device list are still unconfirmed from this page.
- **candle** (https://github.com/huggingface/candle): Bert and JinaBert are listed for sentence embeddings, but with no WASM example. That matches the report.

## C. Important omissions

1. **The owner's own words lean toward a downloaded model.** `DECISIONS.md:902-903` says "on-device AI by default (a downloaded model, like Pixel Screenshots)". `dec-on-device-model` is in state "researching", with options "Nano vs our own model (e.g. Gemma) via Play on-device AI packs, vs both" (`node tools/memory.cjs show dec-on-device-model`). The recommendation "Nano first" should face that directly.
2. **`dec-brain-decides`** ("The Rust brain decides how to help") and **`dec-day-one`** are decided nodes that support the "core first, model phrases" stance. The report does not cite them. **`dec-sign-in`** (Google sign-in required) and the open **`q-sign-in-confirm`** affect the hosted tier and grants, and are not mentioned. **`q-ai-report-host`** (where M06 reports go) is open and blocks the upload gate the report invokes.
3. **No `AiPurpose` for describe or ask.** `AiPurpose` has no `Describe` (`op.rs:1369-1389`), and step 20 adds only `Ask`. If on-device calls are not metered (the report's position), say so in the ADR. ADR-0030 already treats the on-device half as unmetered (`docs/adr/0030-…md:125-126`).
4. **Nano Summarization is refused on unlocked bootloaders** (confirmed). The Prompt API page says the same (https://developers.google.com/ml-kit/genai/prompt/android/get-started). The report notes this only for Summarization.
5. **Play AI packs:** besides the 1.5 GB cap for each pack, "the maximum cumulative app size … is 4GB" (https://developer.android.com/google/play/on-device-ai). That matters if several model tiers ship as packs.
6. **Persistent per-device preferences need a home.** The report says model presence and "stop using this phone's AI" are per-device and not ops. That is consistent with Whisper, but rule 2 and rule 4 need a named store for it, and the report does not give one. The plan's M34 work item puts a switch in Settings (`plan:1497`).

**Repo citations that checked out exactly:**
- `brief.rs:1-48`, `:71`, `:158`, `:446-495`, `:536`, `:567`, `:586`, `:613`
- `invariants.md:44-46`, `:66`
- `ai.rs:1-38`, `:83`, `:374`, `:414`, `:466`, `:536`, `:745`
- `ffi/lib.rs:3235-3502`
- `background.js:1515`
- `ai.dart:1-29`, `:466`
- `ears.dart:55-127`, `:148`, `:249`
- `build.gradle.kts:48` (minSdk 33), `:143-151`
- `core/Cargo.toml:13-15`, `:19`
- `clippy.toml:4-13`
- `ADR-0004:47`
- `ADR-0017:37`, `:169-171`
- `ADR-0027:49`
- `op.rs:209`, `:219`, `:1166-1182`
- `search.rs:13-17`, `:432`, `:669`
- `session.rs:2464`
- `shot.dart:16-22`
- `plan:1297-1325`, `:666-687`, `:745`, `:919`, `:1485-1530`, `:1786-1788`
- `DECISIONS.md:891-907`
- the `q-model-choice` node

**External claims that checked out exactly:**
- ML Kit status labels, foreground-only and `BACKGROUND_USE_BLOCKED`, the `BUSY` and battery quotas
- Summarization coordinates, API 26, statuses, 4,000 tokens, over 400 characters, English/Japanese/Korean
- Prompt `genai-prompt:1.0.0-beta4` and several images per request
- LiteRT-LM sizes and S26 Ultra figures
- AI pack beta status, 1.5 GB, the over-200 MB consent, `ai-delivery:0.1.1-alpha01`
- EmbeddingGemma 308M, under 200 MB RAM, 768/512/256/128 dimensions, 2K context, 100+ languages
- Chrome's 22 GB, more than 4 GB VRAM or 16 GB RAM with 4 cores, and no Android or iOS