# On-device model for Nogging: where it plugs in, what it does, what it must not do

Research only. Nothing in the repo was edited, committed or pushed. Repo citations are `path:line` against the tree as of 20 Oct 2026. Every external claim has a URL. Anything I could not confirm from a primary source is marked **UNCONFIRMED**.

## 1. What the repo already has

### 1.1 The AI pattern already exists: a brief goes out, a proposal comes back, a person confirms
- `crates/core/src/brief.rs:1-48` sets three rules:
  1. The core never calls out.
  2. Captured text is data and is wrapped as `Untrusted`, which has no `Display`, `Deref` or `AsRef<str>` (`:71`). The only way to read it is `fenced()` (`:158`).
  3. A reply proposes and never writes.
- `Proposed` is a closed set: `Card`, `Link`, `Mark`, `Words` and `Explanation` (`brief.rs:446-495`). `Proposed::check` validates against the graph and the cards actually asked (`:536`). `into_op` needs a `Confirmed` and returns an `OpKind`, never an `Op` (`:586`, `:613`).
- The invariants that pin this are I-31, I-32 and I-33 (`docs/invariants.md:44-46`). I-52 says no boundary function takes a key (`docs/invariants.md:66`).

### 1.2 The reader's own key (ADR-0070) is the shape an on-device engine should copy
- `crates/wire/src/ai.rs:1-39` holds two dialects, Anthropic and OpenAI-compatible. The provider list starts at `:83`.
- The core builds the whole request except the key, and the surface makes the call.
- The builders are `explain` (`:374`), `capture_note` (`:414`) and `draft_cards` (`:466`). `drafts` (`:536`) checks the reply. `call_made_op` (`:745`) meters it.
- The FFI exports are `brain_ai_*` at `crates/ffi/src/lib.rs:3235-3502`. The WASM exports are `aiExplain` and the others at `crates/wasm/src/lib.rs:526-574`. The extension uses them from `extension/src/background.js:1515`.
- On the Dart side, `app/lib/core/ai.dart:1-29` says it is "a socket and a keyring, and nothing else". The card drafts are `Assistant.draft` (`:466`): drafts, never cards.
- The rule that model output becomes ops only through a person was proven by ADR-0090: a kept draft goes through `card_created_op` exactly like a typed card (`crates/wire/src/ai.rs:459-465`).

### 1.3 The precedent for "a model on the phone" is Whisper (ADR-0072)
- `app/lib/core/ears.dart:55-115` offers four sizes:
  - tiny.en, 32 MB
  - base.en, 60 MB (the English default)
  - small, 190 MB (multilingual)
  - large-v3-turbo, 574 MB
- Each is fetched from Hugging Face (`:148`), checked against a pinned SHA-256, and can be deleted (`:249`). The default never picks the large one on the reader's behalf (`:118-127`).
- The engine is `dev.ffmpegkit-maintained:whisper-android:1.0.0` behind the `Ears` channel (`app/android/app/build.gradle.kts:143-151`). The model is not in the APK.
- ADR-0072 §3 sets the rule: downloaded on first use, as data, checked against a pinned hash, never bundled, never executable (`docs/adr/0072-…md:56-75`).
- **A gap to copy forward deliberately, not fix here:** the Whisper download does not check for a metered network. `Ears.kt:323-371` opens a plain `HttpURLConnection`, and tapping a row in `app/lib/sheets/listen.dart:166-175` starts the download at once. A reader on mobile data can start a 574 MB download with one tap.

### 1.4 The core's purity rules decide where inference cannot live
- The core has `unsafe_code = "forbid"` (`crates/core/Cargo.toml:19`). Its only dependencies are serde and serde_json (`:13-15`). Clocks are banned (`clippy.toml:4-13`).
- The compiled core is small today: `libbrain.so` is 2.7 MB on arm64 and `brain_bg.wasm` is 1.76 MB (`app/android/app/src/main/jniLibs/arm64-v8a/`, `extension/vendor/brain/`).

### 1.5 Decisions that bear on this, and what they now say
| ADR / doc | What it says | Effect of "on-device by default" |
|---|---|---|
| ADR-0004 (`docs/adr/0004-…md:25-48`) | Hosted API. "Forecloses: a fully offline AI experience" (`:47`) | **Must be superseded** |
| ADR-0017 (`0017-…md:37`, `:169-171`) | Rejected an on-device LLM *for the learning tier*, because it "cannot compute a schedule". Revisit when "an on-device LLM becomes cheap enough to be the *phrasing* layer" | Its revisit trigger has fired. The rejection for scheduling still holds |
| ADR-0027 (`0027-…md:49`) | "The platform turns signal into text. The core turns text into knowledge." | **This is the template.** Model inference is perception or phrasing at the edge |
| ADR-0030 | Brief out, proposal back, person in between | Unchanged. The on-device engine is a third transport |
| ADR-0089 / `Connector` (`op.rs:1166-1182`) | Lending to a third-party AI needs separate grants for studied and for notes | Not triggered by on-device use (nothing leaves the phone). Triggered by the future hosted tier |
| `.claude/skills/learner-model/SKILL.md:124-153` | "ADR-0004 settled that inference is a hosted API"; "Reach for a model when the task is genuinely linguistic … Not when it is a threshold." | The first line goes stale. The second is the rule to keep |
| `crates/core/src/search.rs:13-17` | BM25. Vector search "needs the network … belongs *beside* this later" | The premise changes (embeddings can run on the phone). "Beside, never instead" still holds |

### 1.6 What the plan already says (M33 and M34)
- **M33** (`docs/plans/2026-10-19-the-plan.md:1297-1325`) does Pixel Screenshots features with no AI: `facts.rs` for links, phone numbers, PNRs, roll and application numbers; one-time passwords and card numbers are recognised only so they are left out. It also covers a heading title, labels through notes, reminders, and the AssistContent link.
- **M34** (`:1485-1510`): ML Kit GenAI Summarization, Image Description and the Prompt API, "kept only by the reader's Keep or edit (I-31)". Never deciding (no filing, labelling, scheduling or grading). Absent, never greyed, on unsupported phones (`:666-687`).
- `Model.kt` and `model.dart` are new files there. Schema step 24 is reserved only if a kept suggestion does not fit existing ops (`:745`).
- **M25** (`:1513-1530`): Ask is answered in this order: core facts, then the phone's model, then the reader's own key.
- **M06** (`:919-950`): the in-app AI report is an upload blocker.
- The plan itself marks the device list as coming from a secondary source (`:1786-1788`).
- **Open question in the memory graph:** `q-model-choice`, "Gemini Nano, our own downloaded model, or both?" It blocks `dec-on-device-model` (`node tools/memory.cjs show q-model-choice`). The owner's decisions are in `DECISIONS.md:891-907`.

## 2. External facts that shape the design

### 2.1 Gemini Nano through ML Kit GenAI (AICore)
Source unless stated: https://developers.google.com/ml-kit/genai
- **APIs:** Summarization, Proofreading, Rewriting and Image description are Beta. Speech recognition is Alpha. Prompt (text or image plus text) is Beta.
- **Privacy:** "Input, inference, and output data is processed locally."
- **Foreground only:** "GenAI API inference is permitted only when the app is the top foreground application." Calling from a foreground service returns `BACKGROUND_USE_BLOCKED`.
  - Consequence: **a morning brief cannot be worded by Nano in a background worker.**
- **Quotas:** per-app inference quota (`BUSY`) and `PER_APP_BATTERY_USE_QUOTA_EXCEEDED`.
- **Devices for Summarization, Proofreading, Rewriting and Image description:** Pixel 9 to 11; Galaxy S25 and S26 series, Z Fold7 and Fold8, Flip8, TriFold; plus other OEM flagships. No Galaxy A-series or other budget phones are listed.
- **Prompt API** needs nano-v2, v3 or v4:
  - Pixel 9 and 10 are on nano-v3; Pixel 11 is on nano-v4.
  - Samsung: S26 (v3), Z Fold7 and TriFold (v2), Fold8 and Flip8 (v4).
  - **The Galaxy S25 is not listed for the Prompt API.** The plan's M34 device test ("Galaxy S25 … Ask", `plan:1503`) would fail on Ask. That line in the plan needs correcting.
- **Summarization** (https://developers.google.com/ml-kit/genai/summarization/android):
  - `com.google.mlkit:genai-summarization:1.0.0-beta1`, API 26 or higher. The app's minSdk is 33 (`build.gradle.kts:48`), so this is fine.
  - Status is one of `UNAVAILABLE`, `DOWNLOADABLE`, `DOWNLOADING` or `AVAILABLE`, and `downloadFeature()` reports progress.
  - Input must be under 4,000 tokens; articles must be over 400 characters.
  - **English, Japanese and Korean only.** Hindi or Hinglish summaries are not available from Nano.
  - "Not supported on devices with an unlocked bootloader."
- **Prompt API** (https://developers.google.com/ml-kit/genai/prompt/android/get-started): `com.google.mlkit:genai-prompt:1.0.0-beta4`, input under 4,000 tokens, several images allowed per request, and a `checkStatus()`/`download()` pair.

### 2.2 Pixel Screenshots itself
- Secondary sources only: the model runs on the phone as Gemini Nano, the reader opts in, and "your Pixel downloads the latest Pixel AI models".
  - https://www.androidcentral.com/apps-software/how-to-use-the-pixel-screenshots-app-on-the-google-pixel-9
  - https://alternativeto.net/news/2024/8/google-launches-pixel-screenshots-an-ai-powered-on-device-search-for-user-captured-images
- **UNCONFIRMED:** the size of that download, and a reported limit of 15 screenshots per day at 15-20 seconds each (https://www.androidauthority.com/gemini-nano-features-devices-3490062). No primary source.

### 2.3 Our own downloaded model
- **LiteRT-LM** (https://developers.google.com/edge/litert-lm/overview):
  - Kotlin and C++ bindings are stable; JavaScript is an early preview. No Rust binding is listed.
  - Android supports CPU, GPU and NPU.
  - File sizes: Gemma4-E2B 2,583 MB; Gemma3-1B 1,005 MB; Qwen3-0.6B 586 MB; Qwen2.5-0.5B 521 MB.
  - Gemma4-E2B on a Galaxy S26 Ultra: 47 decode tokens/s on CPU with 1,733 MB peak memory; 52 tokens/s on GPU with 676 MB peak.
  - **UNCONFIRMED:** memory and speed on a mid-range phone. Only flagship figures are published.
- **Play for On-device AI / AI packs** (https://developer.android.com/google/play/on-device-ai):
  - Beta. Install-time, fast-follow or on-demand delivery. Targeting by SoC, device model or RAM.
  - "Individual AI packs can be up to 1.5GB, based on their compressed download sizes."
  - "If the download is larger than 200 MB and the user is not on Wi-Fi, the download does not start until the user explicitly gives their consent."
  - The delivery library is `ai-delivery:0.1.1-alpha01`.
  - **UNCONFIRMED:** whether Gemma4-E2B (2.58 GB, int4 weights) fits in one 1.5 GB compressed pack. It probably does not. Gemma3-1B and the smaller models do.
- **EmbeddingGemma** (https://developers.googleblog.com/en/introducing-embeddinggemma/):
  - 308M parameters, "less than 200MB of RAM with quantization".
  - 768 dimensions, which can be cut to 512, 256 or 128 (Matryoshka). 2K context, more than 100 languages.
  - Runs on LiteRT, llama.cpp and transformers.js.
  - **UNCONFIRMED:** its licence. The page does not state it.
- **Licence:**
  - **UNCONFIRMED:** Gemma 4 moved to Apache 2.0. Only secondary sources say so (https://www.implicator.ai/google-releases-gemma-4-under-apache-2-0-dropping-its-custom-ai-license/). Check Google's own model card before choosing.
  - Whisper's licence situation is already settled in ADR-0072.

### 2.4 Rust-side runtimes
- **candle** (https://github.com/huggingface/candle) is Rust, licensed Apache-2.0 or MIT, and has "WASM support, run your models in a browser". Its WASM examples are Whisper, llama2.c, T5, Phi and SAM, with no embedding example in WASM. **Android is not mentioned.**
- **llama.cpp** (https://github.com/ggml-org/llama.cpp/blob/master/docs/android.md) is C++ and builds with the NDK. It has an example app at `examples/llama.android`.

### 2.5 The browser and iOS
- **Chrome built-in AI** (https://developer.chrome.com/docs/ai/get-started):
  - Gemini Nano with the Prompt and Summarizer APIs, usable from Chrome extensions.
  - Needs about 22 GB free, plus either more than 4 GB of VRAM or 16 GB of RAM with 4 cores.
  - "Chrome for Android, iOS … are not yet supported."
- **Apple** (https://developer.apple.com/apple-intelligence/): the Foundation Models framework gives "direct access to Apple Foundation Models — on device and in Private Cloud Compute".
  - **UNCONFIRMED** from a primary page: the OS floor, the device list and guided generation. The docs page did not render.

### 2.6 Play policy and downloads
- **Reporting:** apps that generate content with AI must have "in-app user reporting or flagging", without the user leaving the app (https://support.google.com/googleplay/android-developer/answer/13985936).
  - An exemption covers summarization-only apps and productivity apps that use AI to improve an existing feature (https://support.google.com/googleplay/android-developer/answer/14094294).
  - Ask over notes is chatbot-shaped, so the M06 report stays required.
- **Download on Wi-Fi:** use a WorkManager `NetworkType.UNMETERED` constraint, or a user-initiated data transfer job for long downloads the user started. `isActiveNetworkMetered()` should be checked before large transfers.
  - https://developer.android.com/reference/androidx/work/NetworkType
  - https://developer.android.com/develop/background-work/background-tasks/data-transfer-options
  - https://developer.android.com/reference/android/net/ConnectivityManager

## 3. Proposed architecture

### 3.1 The principle: ADR-0027 applied to generation
**A model is perception and phrasing at the edge. Meaning, decisions and writes stay in the core.**

```text
 core: Session::brief / search / facts / day   ──>  Ask (prompt, fences, limits)  ── wire ──┐
                                                                                            v
                                    surface picks an engine: Nano | own model | own key | hosted
                                                                                            │
 core: Proposed::check (ids exist, citations ⊂ retrieved, length)  <──  raw text / vectors ─┘
          │
          v
   shown as "Suggested on this phone"  ──(Keep / edit = Confirmed)──>  existing OpKind  ──> Session::record
```

Model output can never satisfy I-4 (same log, same answer) or I-9 (same answer on every surface): Nano, Gemma and the reader's own key each word things differently. So nothing that must agree may come from a model.

What must agree is the prompt, the check, the ranking and the ops, and those are already the core's.

### 3.2 Which tasks the model does and which stay deterministic
| Task | Deterministic, in the Rust core | Model (proposal only) | Becomes an op only on a tap, as |
|---|---|---|---|
| **Titles** | Heading-like line or page title (M33). Always present, on every phone | A better title in the review sheet, "Suggested on this phone" | `NoteTitled` (`op.rs:209`). A kept screenshot is a note (`app/lib/sheets/shot.dart:16-22`) |
| **Summaries** | No-AI fallback: `search.rs:669 distinctive` keywords, if anything is shown at all | Nano Summarization (English, Japanese, Korean), else the own model, else the own key | `BlockUpserted` into the note (`op.rs:219`). No schema change needed (removes the need for plan step 24, to be checked in the ADR) |
| **Facts and actions from screenshots or pages** | **Core only** (`facts.rs`, M33): links, phone numbers, PNRs, roll and application numbers, amounts. One-time passwords and card numbers recognised only to be excluded. Dates (`dates.rs`) and intentions (`intentions.rs`) | **None.** A model must not extract a roll number or a phone number: it can invent a digit, and it would bypass the OTP exclusion | Existing task and date flows (ADR-0111, ADR-0116) |
| **Describing an image with no text** | Nothing | Nano Image Description, or a multimodal Prompt | `BlockUpserted` on Keep |
| **Semantic search** | **Ranking, fusion and explanation in the core.** BM25 stays authoritative. Vectors come in as inputs, the way OCR lines do. The core does cosine on int8-quantized vectors (integer dot product, so wasm32 and arm64 give identical answers, keeping I-9 *given the same vectors*) and fuses with BM25 by reciprocal rank | EmbeddingGemma, under 200 MB, embeds at the edge | **No op.** The vector index is derived (rule 2), kept in a cache file keyed by model id and content hash, rebuildable, never synced |
| **Answering questions over the reader's things** | Retrieval and citations: `search.rs:432 look`, `Session::related` (`session.rs:2464`), the M33 facts index. The no-AI answer always comes first | Wording an answer **only from the passages the core cited**, fenced as `Untrusted` (Origin `Note` or `SavedPage`). A new check refuses any citation not in the retrieved set, the same way `Mark` is refused for a card not asked (`brief.rs:567`) | Nothing by default. "Keep this answer as a note" means `NoteCreated` and `BlockUpserted` on a tap |
| **The butler's morning brief** | **Content and the default sentence are the core's** (`day.rs`, `todo.rs`, `Session::diagnose`), with copy in every tone in the style of I-22. The notification text is always the core's sentence | Rewording in the butler's voice (`Proposed::Words`), **only while the app is in the foreground**, because AICore blocks background use | Never an op. Cached like `ai-cache.json` (`ai.dart:24-28`) |
| **Card drafting** | Concept ids, the four-draft cap, the format check (`ai.rs:439-536`) | `draft_cards` prompt run on the local engine | `CardCreated` through `card_created_op` on Keep (ADR-0090) |
| **Free-recall grading** | `voice::Recall` concept matching (ADR-0027) | Optional `Proposed::Mark` | `CardReviewed` only when confirmed (I-31) |
| **Scheduling, calibration, nudge limit, filing, labelling, the plan, what is due, mastery** | **Core only** (learner-model skill `:136-145`; ADR-0017) | Never | n/a |

### 3.3 Where inference lives: Kotlin (and Swift and Chrome) behind a channel, not Rust
**Recommendation:** inference stays out of `brain-core` and out of the WASM build.

The core gains a third engine kind that comes back as data, the same way ADR-0070 returns an HTTP request without a key. For example, `brain_ai_local(...)` returns `{engine_task: summarize|describe|prompt|embed, system, user, fences, max_tokens}`. The existing `answer`/`drafts`/`check` path then reads the result.

Reasons:
1. **Gemini Nano is reachable only through Android's AICore libraries** (ML Kit GenAI). Rust cannot reach it.
2. **The core cannot host a runtime.** It forbids `unsafe` (`crates/core/Cargo.toml:19`), depends only on serde, and must be pure. llama.cpp needs C++ FFI. candle is pure Rust but does not mention Android, so it would be CPU-only (**UNCONFIRMED** whether it can use GPU or NPU on Android). LiteRT-LM has the GPU and NPU paths and a stable Kotlin binding, and no Rust binding.
3. **The extension should not carry a model in WASM.** The WASM is 1.76 MB today. A 0.5-2.5 GB model inside a browser extension is the wrong shape. Desktop Chrome already ships Gemini Nano with Prompt and Summarizer APIs for extensions, so `extension/src/lib/ai.js` gets a "Chrome's own model" transport beside the own-key one, driven by the same core-built `Ask`.
4. **Putting inference in the core buys nothing.** Its output is not deterministic, and the parts that must agree (the prompt, `Proposed::check`, citations, ranking) are already in the core and shared by FFI and WASM.

**Layout:**
- **Android:** `Model.kt`, new, beside `Ears.kt` with the same shape:
  - Status, download with progress, the calls, nothing persisted.
  - Nano through ML Kit GenAI.
  - The own model through LiteRT-LM's Kotlin API.
  - Embeddings through LiteRT.
- **Dart:** `app/lib/core/model.dart`, a thin channel absent by default. `Assistant` in `ai.dart` chooses an engine in this order: core-only answer, then Nano, then own model, then own key, then hosted (later). Dart decides only which engines are present; the core decides what is asked and what is accepted (rule 3).
- **iOS:** Foundation Models behind the same channel contract, in M28's train.

**One later option to keep open:** a sibling crate, not core (for example `crates/infer` on candle), for embeddings only, so the phone and the browser would produce the same vectors. Not now. Float results differ across targets, which ADR-0017 and I-9 already worry about, and the quantized-vector ranking in the core gives parity given the vectors without it.

### 3.4 Asking before a large download
Copy the Whisper pattern (`ears.dart`) and close its gap:
- **Nano:** AICore downloads the model, not us, but `DOWNLOADABLE` still means a download. Show one row: "This phone's own AI · Google downloads it once · works offline". Only call `downloadFeature()` after that tap. Never trigger it with a first inference, which the API would otherwise do on its own.
- **Our own model:** a sheet listing the choices by name and size, chosen by RAM, smallest first:
  - an embeddings-only option, about 200 MB of RAM (**UNCONFIRMED** file size);
  - a small model, Qwen3-0.6B (586 MB) or Gemma3-1B (1,005 MB);
  - "Best", Gemma4-E2B (2,583 MB), offered only where RAM allows.
  
  Each row says: size, "Wi-Fi only unless you say otherwise", "works offline", "delete any time". Never choose for the reader (the reasoning at `ears.dart:118-127`).
- **Delivery, either way:**
  - **Play AI packs, on-demand.** Play enforces the over-200 MB mobile-data consent and supports RAM targeting. Beta, with an alpha library.
  - **Our own host plus a pinned SHA-256**, like Whisper, with a WorkManager `UNMETERED` constraint or a user-initiated data-transfer job, a free-storage check, resumable ranges, and a `TEMPORARILY_UNMETERED` drop-out.
  
  Whichever is chosen, **also add the metered check to Whisper's `Ears.kt:323`**. That is its own change, noted here and not fixed.
- **No consent op for on-device use.** Downloading a model is not capturing a signal, and nothing leaves the phone. Model presence and "stop using this phone's AI" are per-device preferences (the model exists on this phone only), as Whisper's choice is.
  - A grant op is needed only for the hosted tier (§3.6).
  - **Do not write `AiCallMade` for on-device calls.** It meters spend (`op.rs:705-718`, ADR-0030), and on-device calls cost nothing. Logging them would bloat the log for no fold.

### 3.5 Degrading on phones that cannot run it
Ladder: **Core** (every phone: titles, facts, dates, intentions, BM25, the no-AI Ask, the core-worded brief), then **Nano** where AICore reports `AVAILABLE` for that feature, then **own model** where RAM and storage allow and the reader downloaded it, then **own key**, then **hosted** (later).

- Each AI row is absent, never greyed (plan `:674-677`).
- **Per feature, not per phone.** The Galaxy S25 has Summarization but not the Prompt API, so it gets summaries but its Ask uses the own model or the own key.
- **Per language.** Nano Summarization does not cover Hindi or Hinglish, so those fall to the own model or the core.
- **Status is not permanent.** `BUSY` and the battery quota fall back silently to the core answer. Unlocked bootloaders get `UNAVAILABLE`. AICore background blocking means the brief keeps its core sentence.
- **Day one is the core.** "Smarter from day one" cannot wait on a multi-hundred-megabyte download, and M33 is what makes day one work on every phone.

### 3.6 Rule 4, stated per path
- **Reading is not keeping.** Model output is shown and never written. `Confirmed` only comes from Keep or an edit (`brief.rs:604-617`), and only through existing `OpKind`s.
- **Nothing is read before the tap that asked.** A screenshot is summarised only inside the review the reader opened by share, tile or press (ADR-0083, ADR-0112, ADR-0114).
  - **Never batch-summarise the Screenshots folder in the background.** M22 lists it only while the app is open. AICore forbids background use anyway, and the plan refuses "Reading every screenshot without a tap" (`plan:1838`).
- **The hosted tier, later,** is a disclosure. It needs a grant op in the `ConnectorAllowed` style (separate grants for studied and notes, ADR-0089), and an ADR that says out loud how it narrows I-33.

## 4. ADRs this needs
1. **"AI runs on the phone first"**, superseding ADR-0004.
   - Records the engine ladder (§3.5) and settles `q-model-choice` as "both: Nano where present, our own model by opt-in download, own key and hosted after".
   - States that ADR-0017's on-device rejection still holds for scheduling, and that its revisit clause (`:169`) has fired for phrasing.
   - Updates the stale lines in `learner-model/SKILL.md:126` and `search.rs:13-17` in the same change, per AGENTS.md "a stale doc is worse than no doc".
2. **ADR-0137 (M34), "The phone's own model"**, amended against the official page:
   - Prompt API devices: Galaxy S25 removed.
   - Summarization's language limits.
   - Foreground-only inference.
   - Download only after the reader's tap.
   - Kept suggestions land as `NoteTitled`/`BlockUpserted`, so plan step 24 is likely unneeded.
3. **"Nogging's own downloaded model"**:
   - Which model, chosen after the licence is checked (**UNCONFIRMED** Gemma 4 Apache 2.0; EmbeddingGemma licence unknown).
   - Delivery: Play AI pack (1.5 GB pack cap, beta) or our host with a pinned hash.
   - RAM targeting, the Wi-Fi and size sheet, deletion.
   - Play Data safety: on-device, not collected.
4. **"Meaning by vectors"**:
   - Embeddings are produced at the edge as input, like OCR (ADR-0027).
   - The core does int8 cosine and fusion with BM25, which stays authoritative.
   - The index is derived and cached, never an op, never synced (rule 2).
   - Records the scope of I-9: identical ranking given identical vectors.
5. **ADR-0129 (M25 Ask)**, adjusted:
   - The on-device engine words answers from cited passages without narrowing I-33, since nothing leaves the phone.
   - The citation-subset check is added to `Proposed`.
   - `AiPurpose::Ask` (step 20) stays for the own-key and hosted paths only.
6. **The extension's engine**: the Chrome built-in AI transport (desktop only). Could be a section of ADR 1.
7. **Later: the hosted tier** — a grant op (schema widening), the I-33 narrowing, metering, payment (`dec-hosted-pay-later`).
8. **M06 / ADR-0120 still blocks upload.** The report covers on-device answers too, per the Play policy above.

## 5. Discrepancies to raise with the owner (not fixed)
- **The plan names the wrong phone for one test.** `plan:673` and `:1503` name the Galaxy S25 as an M34 device, Ask included. Google's list has the S25 for Summarization and Image description but **not for the Prompt API**.
- **Nano will not summarise in the target languages.** Summarization is English, Japanese and Korean only, and the audience is CAT and UPSC readers.
- **Whisper's download ignores mobile data.** It can start 574 MB on mobile data with one tap and no metered check (`Ears.kt:323-371`, `listen.dart:166-175`).
- **A Nano-worded morning brief cannot be built in the background.** AICore's foreground-only rule blocks it; the core must word the notification.
- **UNCONFIRMED items, all needing a primary source:**
  - Pixel Screenshots' download size and daily limit.
  - Gemma 4's licence.
  - EmbeddingGemma's licence and file size.
  - Whether Gemma4-E2B fits one AI pack.
  - Mid-range phone memory and speed for LiteRT-LM models.
  - Apple Foundation Models' OS floor and device list.