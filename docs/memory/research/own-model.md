# Our own on-device model for Nogging: research report (20 Oct 2026)

Research only. Nothing in `/home/user/2109` was edited, committed or pushed. Every external claim links to its source. Anything I could not confirm from a primary page is marked **UNCONFIRMED**.

## 1. Bottom line

1. **Gemma 4 E2B is the main candidate, and it changes the licence picture.** It shipped on 2 Apr 2026 under **Apache 2.0**, not the Gemma Terms of Use ([the-decoder](https://the-decoder.com/googles-gemma-4-is-now-available-with-apache-2-0-licensing-for-the-first-time/); the HF card shows `apache-2.0`: [litert-community/gemma-4-E2B-it-litert-lm](https://huggingface.co/litert-community/gemma-4-E2B-it-litert-lm)).
   - Text, image and audio input; 2.58 GB `.litertlm` file.
   - On a 2026 flagship (S26 Ultra): 47 tok/s decode on CPU, 52 on GPU. Peak CPU memory is 1.7 GB on CPU and 676 MB on GPU ([LiteRT-LM Gemma 4 page](https://developers.google.com/edge/litert-lm/models/gemma-4)).
   - Gemma 3, Gemma 3n and EmbeddingGemma 1 are still under the Gemma Terms. Those terms carry redistribution duties and a clause letting Google "restrict (remotely or otherwise)" usage ([Gemma Terms](https://ai.google.dev/gemma/terms)).
2. **For semantic search, use EmbeddingGemma 2 Text 270M.** It is 165 MB on LiteRT-LM ([LiteRT-LM overview](https://developers.google.com/edge/litert-lm/overview)), Apache 2.0, with 8K context ([ai.google.dev](https://ai.google.dev/gemma/docs/embeddinggemma)). It was released 6 Oct 2026 ([vpsranking](https://vpsranking.com/news/ai/ai-2026-10-06-google-embeddinggemma-2/)), so it is two weeks old.
   - transformers.js 4.3.1 supports it ([releases](https://github.com/huggingface/transformers.js/releases)), so the phone and the browser extension can run the **same embedding model**.
3. **Run the model at the edge, not inside the Rust core.** On Android that means LiteRT-LM in Kotlin. The core builds the prompt and checks the reply, exactly as it does for "your own key" today (`crates/wire/src/ai.rs`: the surface makes the call, the core builds the request and runs `Proposed::check` on the answer).
   - This keeps ADR-0027/0051/0072 ("perception at the edge, meaning in the core") and rule 3.
   - Putting llama.cpp inside `libbrain.so` (via `llama-cpp-2`) would grow the two hand-copied `.so` files that AGENTS.md already calls stale-prone. It would also split the phone from the WASM extension, which wants WebGPU.
4. **Deliver from our own CDN (Cloudflare R2), on an explicit tap, verified by SHA-256.** This is the same pattern Whisper already uses (`app/lib/core/ears.dart`).
   - Play's AI packs cap each pack at **1.5 GB compressed** ([Play for On-device AI](https://developer.android.com/google/play/on-device-ai)). Gemma 4 E2B (2.58 GB), E4B and Gemma 3n do not fit in one pack.
   - The Play delivery library is `0.1.1-alpha01` and the program is "beta".
   - AI packs are still a good fit for the *small* models (embeddings, Gemma 3 1B, Qwen3-0.6B) if we want Play's RAM/SoC targeting.
5. **Mid-range numbers are the big gap.** No primary source publishes tokens/s for Snapdragon 7 Gen 3 or Dimensity 7300 with any of these models. My estimates in §4 are **UNCONFIRMED** and must be measured on a real phone before any tier is promised.

## 2. What the repo already has

- **Whisper on device (ADR-0072).** `app/android/app/build.gradle.kts:151` uses `dev.ffmpegkit-maintained:whisper-android:1.0.0`, an arm64-only third-party artifact.
  - `app/lib/core/ears.dart` offers four sizes: tiny.en q5_1 (31 MB), base.en q5_1 (57 MB, the default), small q5_1 (182 MB) and large-v3-turbo q5_0 (574 MB). The ears.dart comment says the turbo one is *"Not verified against this device's engine"*.
  - Models come from `huggingface.co/ggerganov/whisper.cpp/resolve/main/` (ears.dart:148). They are downloaded on request and checked against a pinned SHA-256.
  - Whisper's code and weights are MIT ([openai/whisper](https://github.com/openai/whisper)), and so is whisper.cpp. RAM ≈ 273 MB (tiny), 388 MB (base), 852 MB (small) ([whisper.cpp](https://github.com/ggml-org/whisper.cpp)).
- **OCR, bundled.** `com.google.mlkit:text-recognition:16.0.1` (build.gradle.kts:141), Latin only.
- **Your own key.** `crates/wire/src/ai.rs` supports the Anthropic and OpenAI-shaped dialects, including a local Ollama at `http://localhost`. A local model fits this shape as one more transport.
- **The plan already covers Gemini Nano.** `docs/plans/2026-10-19-the-plan.md` M34 / ADR-0137 uses Gemini Nano through ML Kit GenAI and AICore where the phone has it. This research covers the phones that don't.
- **Platform floor.** `minSdk = 33`, 64-bit ABIs only (ADR-0075).

## 3. Why Gemini Nano is not enough

ML Kit GenAI (Gemini Nano) has three limits that matter here ([ML Kit GenAI](https://developers.google.com/ml-kit/genai)):

- **Device coverage.** It runs on Pixel 9–11, some Galaxy S25/S26 and foldables, and some Honor, iQOO, OnePlus, OPPO, Xiaomi and vivo models. That is essentially flagships, not the mid-range phones Indian GMAT/CAT/UPSC students mostly carry. That last point is my inference, **UNCONFIRMED**.
- **Status.** Every API is Beta or Alpha.
- **Foreground only.** Calls from the background, *including from a foreground service*, return `BACKGROUND_USE_BLOCKED`. There are also per-app and daily battery quotas.

Chrome's built-in Gemini Nano (the Prompt API) is desktop only. "Chrome for Android, iOS … are not yet supported." It also needs 22 GB free disk and either a GPU with more than 4 GB VRAM or 16 GB RAM with 4+ cores ([Chrome Prompt API](https://developer.chrome.com/docs/extensions/ai/prompt-api)).

## 4. Model comparison

"2024 flagship" means Galaxy S24 Ultra (Snapdragon 8 Gen 3) unless noted. Decode tok/s is shown as CPU / GPU.

| Model | Disk (quantized) | RAM measured | Decode tok/s, flagship | Mid-range 2024 (SD 7 Gen 3 / D7300, 8 GB) | Modalities | Licence |
|---|---|---|---|---|---|---|
| **Gemma 4 E2B** | 2,583 MB `.litertlm`; 2,008 MB web build, text only ([card](https://huggingface.co/litert-community/gemma-4-E2B-it-litert-lm)); GGUF Q4_K_M 3.11 GB ([unsloth](https://huggingface.co/unsloth/gemma-4-E2B-it-GGUF)) | 1,733 MB on CPU; 676 MB CPU memory on GPU (S26 Ultra). Embeddings are memory-mapped; text-only weights "as low as 0.8 GB" | **S26 Ultra (2026): 46.9 / 52.1**; MTP gives up to 2.2× on GPU and 1.5× on CPU ([Gemma 4 page](https://developers.google.com/edge/litert-lm/models/gemma-4)). No 2024-flagship figure published | **UNCONFIRMED.** Estimate ≈ 10–25 tok/s on CPU (§4.1) | text, image, audio; 128K context ([the-decoder](https://the-decoder.com/googles-gemma-4-is-now-available-with-apache-2-0-licensing-for-the-first-time/)); 32K in LiteRT-LM | **Apache 2.0** |
| **Gemma 4 E4B** | 3,654 MB ([card](https://huggingface.co/litert-community/gemma-4-E4B-it-litert-lm)) | 3,283 MB on CPU; 710 MB on GPU | S26 Ultra: 17.7 / 22.1; with speculative decoding 21–49 on GPU | **UNCONFIRMED.** Likely too heavy for 8 GB on CPU | text, image, audio | **Apache 2.0** |
| Gemma 3n E2B | 3.66 GB on HF ([files](https://huggingface.co/google/gemma-3n-E2B-it-litert-lm/tree/main)); LiteRT-LM table says 2,965 MB ([overview](https://developers.google.com/edge/litert-lm/overview)). The two figures disagree | not published | 16.1 / 15.6; Vivo X300 Pro NPU 28.4 ([card](https://huggingface.co/google/gemma-3n-E2B-it-litert-lm)) | **UNCONFIRMED** ≈ 5–11 | text, image, audio | Gemma ToU |
| Gemma 3n E4B | 4,235 MB ([overview](https://developers.google.com/edge/litert-lm/overview)) | not published | 9.2 / 9.4 ([card](https://huggingface.co/google/gemma-3n-E4B-it-litert-lm)) | **UNCONFIRMED**, too slow | text, image, audio | Gemma ToU |
| **Gemma 3 1B** | 529 MB int4 QAT `.litertlm` ([card](https://huggingface.co/litert-community/Gemma3-1B-IT)) | 1,009 MB on CPU (LiteRT-LM) | 55 / 49; S25 Ultra NPU 85 | **UNCONFIRMED** ≈ 18–37 | text | Gemma ToU |
| Gemma 3 270M | 304 MB q8 `.litertlm` ([files](https://huggingface.co/litert-community/gemma-3-270m-it/tree/main)) | not published; GPU path is "WIP" ([card](https://huggingface.co/litert-community/gemma-3-270m-it)) | not published (sibling FunctionGemma 270M: ~154 decode on S25 Ultra CPU, 513 MB RSS; via search snippet, **UNCONFIRMED**) | **UNCONFIRMED** | text; meant for fine-tuned narrow tasks | Gemma ToU |
| Gemma 3 4B | GGUF Q4_K_M 2.49 GB + mmproj 851 MB ([bartowski](https://huggingface.co/bartowski/google_gemma-3-4b-it-GGUF)); not in the LiteRT-LM table | not published | not published | **UNCONFIRMED** | text, image | Gemma ToU |
| **EmbeddingGemma 2 Text 270M** | 165 MB `.litertlm` ([overview](https://developers.google.com/edge/litert-lm/overview)); full 740M multimodal build 485 MB | ~191 MB text-only on Pixel 11 Pro (secondary source, [vpsranking](https://vpsranking.com/news/ai/ai-2026-10-06-google-embeddinggemma-2/), **UNCONFIRMED**) | not published | **UNCONFIRMED** | text (the 740M build adds image, audio, video) | **Apache 2.0** ([ai.google.dev](https://ai.google.dev/gemma/docs/embeddinggemma)) |
| EmbeddingGemma 1 (300M) | 179–196 MB ([card](https://huggingface.co/litert-community/embeddinggemma-300m)) | 110 MB RSS on CPU at 256 tokens | S25 Ultra CPU: 66 ms / 256 tokens, 549 ms / 1024 tokens; NPU 7.8 ms / 256 | **UNCONFIRMED** | text, 2K context | Gemma ToU |
| Qwen3-0.6B | 586 MB `.litertlm` ([overview](https://developers.google.com/edge/litert-lm/overview)) | not published | not published | **UNCONFIRMED** | text | Apache 2.0 (Qwen3 licence **UNCONFIRMED** from a primary page) |
| Qwen3.5-2B | GGUF Q4_K_M 1.28 GB ([unsloth](https://huggingface.co/unsloth/Qwen3.5-2B-GGUF)) | not published | not published | **UNCONFIRMED** | text and vision (OCRBench 84.5), 262K context ([card](https://huggingface.co/Qwen/Qwen3.5-2B)) | Apache 2.0. Its card scopes it to "prototyping, fine-tuning, research". It uses a Gated DeltaNet hybrid architecture; whether LiteRT-LM supports it is **UNCONFIRMED** |
| Phi-4-mini (3.8B) | 3,906 MB ([card](https://huggingface.co/litert-community/Phi-4-mini-instruct)) | **5,308 MB** peak RSS on CPU | 7.3 / 10.4 | not viable on 8 GB | text | MIT |
| Llama 3.2 1B / 3B | GGUF Q4_K_M 0.81 GB / 2.02 GB ([1B](https://huggingface.co/bartowski/Llama-3.2-1B-Instruct-GGUF), [3B](https://huggingface.co/bartowski/Llama-3.2-3B-Instruct-GGUF)) | not published | Snapdragon 865 llama.cpp *estimates*: 1B Q4 18, 3B Q5 7.7 ([dispatchAI](https://huggingface.co/datasets/dispatchAI/on-device-latency)) | **UNCONFIRMED** | text | Llama 3.2 Community Licence (§5) |

### 4.1 How I estimated mid-range speed (UNCONFIRMED)

- Decode speed is "primarily constrained by memory bandwidth" ([arXiv 2410.03613](https://arxiv.org/html/2410.03613v1)).
- Snapdragon 8 Gen 3 has LPDDR5X at 4800 MHz over 4×16-bit, about 76.8 GB/s ([NextPit](https://www.nextpit.de/news/qualcomm-praesentiert-den-snapdragon-8-gen-3)).
- For Snapdragon 7 Gen 3 and Dimensity 7300, sources conflict between 51.2 GB/s and 25.6 GB/s ([91mobiles](https://www.91mobiles.com/processor/qualcomm-snapdragon-7-gen-3-pdp), [geektopia](https://www.geektopia.es/es/product/mediatek/dimensity-7300/), [MediaTek](https://www.mediatek.com/products/smartphones-2/mediatek-dimensity-7300)). The Dimensity 7300 has 4×A78 cores and a Mali-G615 MC2 GPU.
- Scaling the flagship figures by 0.33–0.67 gives the ranges in the table. The weaker cores could push them lower.
- **Mali GPUs may be slower than the CPU.** One user reported Gemma 3n E2B at ~1 tok/s on GPU vs ~6.5 on CPU on a Dimensity 9400 ([gallery #35](https://github.com/google-ai-edge/gallery/issues/35)). The CPU backend should be the default on MediaTek until measured.
- **What to do next:** measure on one Snapdragon 7-class phone and one Dimensity 7300 phone. The AI Edge Gallery app reportedly has a benchmark screen (**UNCONFIRMED**). The `constellation` AVD is x86_64 and will not represent phone speed.

## 5. Licences in practice

**Apache 2.0** (Gemma 4, EmbeddingGemma 2, Qwen3.5) and **MIT** (Phi-4-mini, Whisper, llama.cpp):
- Ship the licence text and attribution. No usage policy is passed on to readers, and there is no remote-restriction clause.
- Sources: [llama.cpp licence](https://github.com/ggml-org/llama.cpp), LiteRT-LM is Apache 2.0 ([repo](https://github.com/google-ai-edge/LiteRT-LM)).

**Gemma Terms of Use** (Gemma 3 270M/1B/4B, Gemma 3n, EmbeddingGemma 1), last modified 1 Apr 2026 ([terms](https://ai.google.dev/gemma/terms)):
- **Redistribution (§3.1).** We must:
  - include the §3.2 use restrictions "as an enforceable provision" in our terms with readers;
  - give recipients a copy of the agreement;
  - mark any modified files;
  - ship a `NOTICE` file reading "Gemma is provided under and subject to the Gemma Terms of Use found at ai.google.dev/gemma/terms".
  - Mirroring these weights on R2 counts as distribution.
- **Outputs (§3.3).** "Google claims no rights in Outputs."
- **Remote restriction.** Google "reserves the right to restrict (remotely or otherwise) usage".
- **Prohibited Use Policy** ([policy](https://ai.google.dev/gemma/prohibited_use_policy)). The parts relevant to a whole-life assistant:
  - no automated decisions affecting rights or well-being (finance, legal, employment, healthcare and similar);
  - no unlicensed medical, legal or financial practice;
  - no presenting AI output as human work to deceive.
- **Gating.** The HF repos are gated (you must accept the conditions), so the app cannot fetch them anonymously from HF. We would have to mirror them.

**Llama 3.2 Community Licence** ([text](https://github.com/meta-llama/llama-models/blob/main/models/llama3_2/LICENSE)):
- show "Built with Llama";
- ship a Notice file;
- any derived model's name must begin with "Llama";
- follow the Acceptable Use Policy;
- a separate licence is needed above 700M MAU.
- It is the most burdensome option and has no advantage over Gemma 4 or Qwen here.

**Play for On-device AI** adds one more rule: "Models downloaded by Play for On-device AI should only be used by your apps" ([doc](https://developer.android.com/google/play/on-device-ai)).

## 6. Delivery options

| | Play for On-device AI (AI packs) | Play Asset Delivery | Own CDN (Cloudflare R2) |
|---|---|---|---|
| Status | **Beta**; `com.google.android.play:ai-delivery:0.1.1-alpha01` ([doc](https://developer.android.com/google/play/on-device-ai)) | AI packs are PAD's model-specific form, with the same install-time / fast-follow / on-demand modes. A general PAD size table is **UNCONFIRMED**; I did not fetch the PAD page | Already in use for Whisper (from HF today) |
| Modes | install-time (inside the APK), fast-follow (background after install), on-demand (requested at runtime) | same | Only when the reader taps (the rule-4 shape) |
| Size | **1.5 GB per pack (compressed)**; 4 GB cumulative per generated app variant | — | Any size; resumable range requests are our job |
| Device targeting | By RAM (`min_bytes`/`max_bytes`), device model (≤10,000 IDs), SoC (`manufacturer`/`model`, e.g. `QTI SM8750`), system features. Devices outside the targets get an **empty** pack variant. Needs AGP ≥ 8.10 and a gradle flag | — | Our own logic: check RAM and SoC on the phone, then choose the file |
| Code | "AI packs only contain models. Java/Kotlin and native libraries are not allowed." The runtime goes in the base or a feature module | — | The runtime `.so` must ship in the AAB anyway (see policy below) |
| Mobile data | More than 200 MB off Wi-Fi needs explicit user consent (`WAITING_FOR_WIFI`) | — | We write our own consent step; Play's 200 MB threshold is a sensible copy |
| Updates | Packs update **with the app binary**, with patching | — | Independent of releases; pin by SHA-256 as ears.dart does |
| Cost | "at no additional cost" | — | R2 stores at $0.015/GB-month, 10 GB free, **egress free**, Class B reads $0.36 per million ([R2 pricing](https://developers.cloudflare.com/r2/pricing/)). A 2.6 GB file costs about $0.04/month to store |
| iOS / extension | Android only | Android only | One source for all three surfaces |

**Play policy.** "An app may not download executable code (such as dex, JAR, .so files) from a source other than Google Play." Code running in a VM or interpreter with indirect API access is exempt ([Device and Network Abuse](https://support.google.com/googleplay/android-developer/answer/9888379?hl=en)).
- The policy page does not mention ML models at all. Treating a weights file as data, not code, is an interpretation (ADR-0072 already relies on it). It is not stated Play policy: **UNCONFIRMED by Google**.
- The safe line stays the same: the inference engine (`liblitertlm*.so`, llama.cpp, whisper) ships in the AAB, and only weights are downloaded.

**Suggested split:**
- R2 for Gemma 4 E2B/E4B and anything over 1.5 GB.
- Optionally, an on-demand AI pack with RAM targeting for the small models.
- Splitting a 2.58 GB file across two packs and joining it on the phone is possible in principle, but costs double the disk temporarily and is unproven: **UNCONFIRMED**.
- Moving Whisper and the LLM off huggingface.co onto our own host also removes a third party from the privacy policy. The plan (line 898) already says that row is missing.

## 7. Runtimes

| Runtime | Android | From Rust? | Browser | Notes |
|---|---|---|---|---|
| **LiteRT-LM** | Kotlin (stable) via `com.google.ai.edge.litertlm:litertlm-android` ([Android guide](https://ai.google.dev/edge/litert-lm/android)). CPU, GPU and NPU; multimodal; tool use; MTP | The repo has a `rust/` folder holding only a `BUILD` file; status **UNCONFIRMED**. The C++ API is stable | JS API, Early Preview | Apache 2.0. Google says it powers Chrome, ChromeOS, Pixel Watch and AI Edge Gallery ([blog, 19 May 2026](https://developers.googleblog.com/en/blazing-fast-on-device-genai-with-litert-lm/)). iOS Swift is Early Preview. Flutter support is "Community" (`flutter_gemma`) ([overview](https://developers.google.com/edge/litert-lm/overview)) |
| MediaPipe LLM Inference | Works, but "now in **maintenance-only** mode … migrate to LiteRT-LM" ([guide](https://developers.google.com/edge/mediapipe/solutions/genai/llm_inference)) | — | Web, same status | Do not start new work on it |
| **llama.cpp** | NDK build (`ANDROID_PLATFORM=android-28`, arm64); CPU with KleidiAI/SME2 ([android.md](https://github.com/ggml-org/llama.cpp/blob/master/docs/android.md)). OpenCL backend for Adreno 750/830; Adreno 6xx "likely not supported"; best with pure Q4_0 ([OpenCL doc mirror](https://huggingface.co/CrashOverrideX/Quillan-Ronin/blob/main/llama.cpp/docs/backend/OPENCL.md)). Hexagon and Vulkan backends exist ([repo](https://github.com/ggml-org/llama.cpp)) | `llama-cpp-2` 0.1.160, MIT/Apache. It "does not attempt to create a stable API" ([docs.rs](https://docs.rs/llama-cpp-2)); its Android cross-compile path is **UNCONFIRMED** | WebGPU backend listed | MIT. Widest model coverage (Qwen3.5, Llama, Phi), but no first-party Gemma 4 audio path (**UNCONFIRMED**) |
| candle | No Android LLM benchmark found | Native Rust | WASM | **UNCONFIRMED** for phone use |
| burn / Burn-LM | Burn-LM is alpha (Aug 2025) ([burn blog](https://burn.dev/blog)) | Native Rust | WebGPU | Not production-ready for this |
| ort (ONNX Runtime) | 2.0.0-rc.14 ([ort.pyke.io](https://ort.pyke.io/)). On Android you must build the NNAPI/XNNPACK providers yourself ("system" linking) | Native Rust | `ort-web` | NNAPI is **deprecated in Android 15** ([migration guide](https://developer.android.com/ndk/guides/neuralnetworks/migration-guide)) |
| WebLLM | — | — | MV3 service-worker engine; cache in Cache API, IndexedDB or OPFS. Apache 2.0 ([repo](https://github.com/mlc-ai/web-llm)) | Its README model list (Gemma-2B, Qwen2, Phi 3, Llama 3) looks dated; Gemma 4 support is **UNCONFIRMED** |
| transformers.js | — | — | v4 has a C++ WebGPU runtime; Gemma 4 (4.0.1/4.1.0), Qwen3.5, **EmbeddingGemma 2 (4.3.1)** ([releases](https://github.com/huggingface/transformers.js/releases)). Apache 2.0 ([repo](https://github.com/huggingface/transformers.js)) | A Gemma 4 E2B Chrome extension built on it exists ([pyimagesearch](https://pyimagesearch.com/2026/07/27/running-gemma-4-in-the-browser-with-transformers-js-and-webgpu/)) |

**Browser extension specifics:**
- WebGPU in service workers arrived in Chrome 124 ([Chrome blog](https://developer.chrome.com/blog/new-in-webgpu-124)). `extension/manifest.json` says `"minimum_chrome_version": "110"`, so it would have to rise.
- The web build of Gemma 4 E2B is 2,008 MB, text only, and needs ~1.8 GB of GPU memory on an M4 Max ([card](https://huggingface.co/litert-community/gemma-4-E2B-it-litert-lm)).
- The extension's storage quota for a 2 GB cached model is **UNCONFIRMED**.

## 8. OCR (ML Kit Text Recognition v2)

From the [ML Kit docs](https://developers.google.com/ml-kit/vision/text-recognition/v2/android):

| | Bundled (what we ship) | Unbundled |
|---|---|---|
| Artifact | `com.google.mlkit:text-recognition:16.0.1` (+ `-devanagari`, `-chinese`, `-japanese`, `-korean`) | `play-services-mlkit-text-recognition:19.0.1` |
| Size | ~4 MB per script per architecture | ~260 KB per script per architecture; the model comes through Google Play services |
| First use | immediate | may wait on a download; early calls return nothing |

- **Devanagari** is available in both forms. That matters for Hindi and, later, UPSC; adding it bundled costs about another 4 MB per ABI.
- ML Kit processes input "fully … on-device" but "send[s] metrics about the performance and utilization of the APIs" to Google ([ML Kit terms](https://developers.google.com/ml-kit/terms)). The plan already flags this for Data safety.
- Keep ML Kit for OCR. A vision LLM (Gemma 4 E2B, or Qwen3.5-2B with OCRBench 84.5) is far heavier and better used to *describe* an image with no text.

## 9. Speech

- **Keep Whisper.** It is MIT and already wired up behind `Ears`.
- **Fragile point:** `whisper-android:1.0.0` is a third-party arm64-only artifact, and large-v3-turbo is unverified on it (ears.dart:95). A whisper.cpp build of our own (MIT, Android sample in the repo) would remove that dependency.
- **Alternatives:**
  - ML Kit GenAI Speech Recognition, Basic mode: "most Android devices with API level 31+", but **Alpha** ([ML Kit GenAI](https://developers.google.com/ml-kit/genai)).
  - Gemma 4 E2B accepts audio, so one 2.58 GB download could cover both thinking and dictation. Its quality against Whisper on Indian English and Hinglish is **UNCONFIRMED** and needs a test before dropping Whisper.

## 10. How this fits the repo rules

- **Rule 3 (the core owns logic).** Keep the model as a *provider*.
  - The core (wire layer) builds the prompt and grammar, and runs `Proposed::check` on what comes back. A new `Dialect`, or a "local" provider, carries it.
  - The edge runs it: Kotlin LiteRT-LM on Android, Swift later on iOS, transformers.js or LiteRT-LM JS in the extension.
  - Model output stays non-deterministic and must never feed projections except as a reader-confirmed op (the plan's I-31).
- **Rule 2 (derived state).** Embedding vectors are a derived index: rebuildable from the log, never in the log, and recomputed per device rather than synced. Vectors may differ slightly between runtimes and quantizations (**UNCONFIRMED** how much). The cosine ranking can live in the core with vectors passed in as arguments.
- **Rule 4 (explicit action).**
  - The model download is a tap, as Whisper's is.
  - Inference over a caught item happens only after Keep (the ADR-0080 trap).
  - Background inference is technically possible with our own model, unlike Gemini Nano, but it would need its own consent op and an ADR.
- **Rule 5 / ADRs.** These need decision records:
  - choice of model family;
  - CDN vs AI packs;
  - tiering by RAM;
  - whether to prefer Gemini Nano or our own model on phones that have both (consistency vs. download size).

**Suggested tiers.** These rest on the UNCONFIRMED mid-range numbers above and must be measured first.

| Tier | Phones | What runs |
|---|---|---|
| 0 | every phone | core rules only, no model |
| S | any arm64 phone | EmbeddingGemma 2 Text (165 MB) for semantic search, plus Qwen3-0.6B (Apache, 586 MB) or Gemma 3 1B (Gemma ToU, 529 MB) for titles and short rewrites |
| M | ≥ 8 GB RAM | Gemma 4 E2B (2.58 GB, Apache), CPU backend by default on MediaTek |
| L | ≥ 12 GB RAM | Gemma 4 E4B |
| Nano | phones with Gemini Nano | AICore, per M34 |

## 11. Still UNCONFIRMED (to settle before an ADR)

- Tokens/s and peak RSS on SD 7 Gen 3, Dimensity 7300 and Exynos 1480 for Gemma 4 E2B, Gemma 3 1B and EmbeddingGemma 2. No primary source has them.
- Whether Gemma 4 E2B fits inside an 8 GB phone's per-app memory budget while the app is running.
- Whether a >1.5 GB model can be split across AI packs and loaded, and how well int4 weights compress.
- The size of the LiteRT-LM Android `.so` per ABI, and whether it supports the x86_64 emulator.
- The status of LiteRT-LM's `rust/` and `c/` directories.
- Whether the `litert-community` Gemma 4 repos are gated (they need direct download for a mirror).
- Whether WebLLM supports Gemma 4.
- The extension's storage quota for a ~2 GB model.
- Gemma 4 audio ASR quality against Whisper for Indian English and Hinglish.
- Google's own position on downloaded model files under the executable-code policy.

## Sources

- https://developer.android.com/google/play/on-device-ai
- https://support.google.com/googleplay/android-developer/answer/9888379?hl=en
- https://support.google.com/googleplay/android-developer/answer/16559646?hl=en
- https://developers.google.com/edge/mediapipe/solutions/genai/llm_inference
- https://developers.googleblog.com/en/blazing-fast-on-device-genai-with-litert-lm/
- https://developers.google.com/edge/litert-lm/overview
- https://developers.google.com/edge/litert-lm/models/gemma-4
- https://ai.google.dev/edge/litert-lm/android
- https://github.com/google-ai-edge/LiteRT-LM
- https://github.com/google-ai-edge/LiteRT-LM/tree/main/rust
- https://huggingface.co/litert-community/gemma-4-E2B-it-litert-lm
- https://huggingface.co/litert-community/gemma-4-E4B-it-litert-lm
- https://huggingface.co/google/gemma-3n-E2B-it-litert-lm
- https://huggingface.co/google/gemma-3n-E2B-it-litert-lm/tree/main
- https://huggingface.co/google/gemma-3n-E4B-it-litert-lm
- https://huggingface.co/litert-community/Gemma3-1B-IT
- https://huggingface.co/litert-community/gemma-3-270m-it
- https://huggingface.co/litert-community/gemma-3-270m-it/tree/main
- https://huggingface.co/litert-community/embeddinggemma-300m
- https://huggingface.co/google/embeddinggemma-300m
- https://ai.google.dev/gemma/docs/embeddinggemma
- https://developers.googleblog.com/en/introducing-embeddinggemma/
- https://vpsranking.com/news/ai/ai-2026-10-06-google-embeddinggemma-2/
- https://huggingface.co/litert-community/Phi-4-mini-instruct
- https://huggingface.co/Qwen/Qwen3.5-0.8B
- https://huggingface.co/Qwen/Qwen3.5-2B
- https://artificialanalysis.ai/articles/qwen3-5-small-models
- https://huggingface.co/unsloth/Qwen3.5-2B-GGUF
- https://huggingface.co/unsloth/gemma-4-E2B-it-GGUF
- https://huggingface.co/bartowski/google_gemma-3-4b-it-GGUF
- https://huggingface.co/bartowski/Llama-3.2-1B-Instruct-GGUF
- https://huggingface.co/bartowski/Llama-3.2-3B-Instruct-GGUF
- https://github.com/meta-llama/llama-models/blob/main/models/llama3_2/LICENSE
- https://the-decoder.com/googles-gemma-4-is-now-available-with-apache-2-0-licensing-for-the-first-time/
- https://ai.google.dev/gemma/terms
- https://ai.google.dev/gemma/prohibited_use_policy
- https://huggingface.co/datasets/dispatchAI/on-device-latency
- https://arxiv.org/html/2410.03613v1
- https://github.com/google-ai-edge/gallery/issues/35
- https://www.nextpit.de/news/qualcomm-praesentiert-den-snapdragon-8-gen-3
- https://www.91mobiles.com/processor/qualcomm-snapdragon-7-gen-3-pdp
- https://www.geektopia.es/es/product/mediatek/dimensity-7300/
- https://www.mediatek.com/products/smartphones-2/mediatek-dimensity-7300
- https://github.com/ggml-org/llama.cpp
- https://github.com/ggml-org/llama.cpp/blob/master/docs/android.md
- https://huggingface.co/CrashOverrideX/Quillan-Ronin/blob/main/llama.cpp/docs/backend/OPENCL.md
- https://docs.rs/llama-cpp-2
- https://ort.pyke.io/
- https://developer.android.com/ndk/guides/neuralnetworks/migration-guide
- https://burn.dev/blog
- https://github.com/mlc-ai/web-llm
- https://github.com/huggingface/transformers.js
- https://github.com/huggingface/transformers.js/releases
- https://pyimagesearch.com/2026/07/27/running-gemma-4-in-the-browser-with-transformers-js-and-webgpu/
- https://developer.chrome.com/blog/new-in-webgpu-124
- https://developer.chrome.com/docs/extensions/ai/prompt-api
- https://developers.google.com/ml-kit/genai
- https://developers.google.com/ml-kit/vision/text-recognition/v2/android
- https://developers.google.com/ml-kit/terms
- https://developers.cloudflare.com/r2/pricing/
- https://github.com/ggml-org/whisper.cpp
- https://github.com/openai/whisper

**Repo files read:**
- `/home/user/2109/app/lib/core/ears.dart`
- `/home/user/2109/app/android/app/build.gradle.kts`
- `/home/user/2109/docs/adr/0072-the-recogniser-is-replaceable-and-the-syllabus-biases-it.md`
- `/home/user/2109/crates/wire/src/ai.rs`
- `/home/user/2109/docs/plans/2026-10-19-the-plan.md`
- `/home/user/2109/extension/manifest.json`