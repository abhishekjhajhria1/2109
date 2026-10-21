# Gemini Nano for third-party Android apps (research, 20 Oct 2026)

**Scope:** AICore, the ML Kit GenAI APIs, the Google AI Edge SDK, supported devices, how the model downloads, limits, quotas, background use, latency, cost, Play policy, and the Kotlin API shape. Every external claim has a URL next to it. **UNCONFIRMED** marks anything I could not verify from a primary source. I made no repo edits. I read a few repo files only to connect the findings to existing decisions.

---

## 0. Summary for the owner

1. **Third-party apps can use it now.** It comes through the **ML Kit GenAI APIs**, which run on top of **AICore**, the Android system service that owns the Gemini Nano model. The model is shared by every app on the phone. Your app never ships it or stores it. https://developer.android.com/ai/gemini-nano
2. **It only reaches recent high-end phones.** The official list covers about 80 models from 14 brands, almost all launched from late 2024 onward. India has no official install-base figure. My estimate is **low single digits % of Android phones in use in India today** (**UNCONFIRMED**; reasoning in §3). Plan for Nano as an **upgrade on capable phones, not the default path**. The fallback should be the reader's own key, which ADR-0070 already supports, or a hosted tier later.
3. **It only works while the app is in the foreground.** Calls from the background, *including from a foreground service*, are refused with `BACKGROUND_USE_BLOCKED`. https://developers.google.com/ml-kit/genai. This rules out overnight digests, WorkManager jobs, and processing triggered by a notification.
4. **The context window is small.** About 4,000 input tokens for Prompt and Summarization. Proofreading and Rewriting take fewer than 256 tokens. Google discourages outputs over about 256 tokens in the hybrid SDK. Multi-turn chat is **not supported** in AICore. A Jarvis-style assistant built on Nano has to be many short single-turn calls, with the memory and orchestration held by the Rust core.
5. **The terms are a real constraint for this app.** The ML Kit GenAI Additional Terms say *"You must be 18 years of age or older to use the APIs"* and bar apps *"directed towards or is likely to be accessed by individuals under the age of 18."* https://developers.google.com/ml-kit/genai-terms. GMAT, GRE, CAT and UPSC readers are adults, but any move toward school exams (JEE, NEET, boards) would conflict with these terms.
6. **Google charges nothing per call.** https://developers.google.com/ml-kit/genai. ML Kit does send diagnostics metrics to Google, and you must tell users about that (§8).
7. **The Google AI Edge SDK is not the path any more.** It was the experimental, Pixel 9-only route. Google's experimental-access page now sends developers to the ML Kit Prompt API. That page now returns 404. https://developer.android.google.cn/ai/gemini-nano/experimental?hl=tr. The current mechanism is ML Kit GenAI, or Firebase AI Logic hybrid if you want a cloud fallback.

---

## 1. Architecture: AICore, ML Kit GenAI, AI Edge SDK, Firebase hybrid

| Layer | What it is | Status (Oct 2026) | Source |
|---|---|---|---|
| **AICore** | Android system service. Holds Gemini Nano, the LoRA adapters and the safety filters, and runs them on the NPU or GPU. Has no internet access of its own: *"All internet requests, including model downloads, are routed through the open-source Private Compute Services companion APK."* Keeps *"no record of the input data or the resulting outputs."* | Shipping | https://developer.android.com/ai/gemini-nano |
| **ML Kit GenAI APIs** | The supported developer surface. Six APIs: Summarization, Proofreading, Rewriting, Image Description, Speech Recognition, Prompt | Five in **Beta**, Speech Recognition in **Alpha** | https://developers.google.com/ml-kit/genai |
| **Google AI Edge SDK** (experimental access) | The earlier route. Pixel 9 only, text only, development only | Superseded. Google recommends the ML Kit Prompt API. The English page now returns 404 | https://developer.android.google.cn/ai/gemini-nano/experimental?hl=tr ; https://www.androidauthority.com/gemini-nano-ml-kit-genai-api-3558292 |
| **Firebase AI Logic hybrid** | One client that tries Nano first through the ML Kit Prompt API and falls back to Gemini Flash or Pro in the cloud | **Experimental**. `firebase-ai-ondevice:16.0.0-beta06` | https://firebase.google.com/docs/ai-logic/hybrid/android/get-started |
| **AICore Developer Preview** | Opt-in program for testers to try preview models, now Gemma 4 / Nano 4. Requires joining a Google group and the AICore beta | Preview only. The terms forbid production use of "Preview" services | https://developers.google.com/ml-kit/genai/aicore-dev-preview ; https://developers.google.com/ml-kit/genai-terms |

**Model generations:**
- **nano-v2 and nano-v3** are on consumer devices now.
- **nano-v4** is listed for Pixel 11 and Galaxy Z Flip8 / Fold8 / Fold8 Ultra. https://developers.google.com/ml-kit/genai
- Nano 4 is based on **Gemma 4**, in two sizes: **E2B (fast)** and **E4B (full)**. Google claims it is *"up to 4x faster than previous versions and uses up to 60% less battery,"* supports 140+ languages, and takes text, image and audio input. https://android-developers.googleblog.com/2026/04/AI-Core-Developer-Preview.html
- The Prompt API's v3 model was described at alpha as *"built on the same architecture as Gemma 3n."* https://developer.android.com/blog/posts/ml-kit-s-prompt-api-unlock-custom-on-device-gemini-nano-experiences

**The "Google screenshot app" the owner mentioned** is almost certainly **Pixel Screenshots**. It uses *"Gemini Nano with Multimodality"* to title, summarise and suggest actions on screenshots, and launched as Pixel 9-only. https://store.google.com/intl/en/ideas/articles/pixel-screenshots ; https://androidcentral.com/apps-software/how-to-use-the-pixel-screenshots-app-on-the-google-pixel-9. A third-party app can build a similar flow with the Prompt API (image plus text). It would be subject to Nogging's own rule 4: nothing is read until the reader taps Keep, as ADR-0080 and ADR-0112 already require.

---

## 2. The APIs, one by one

All of them need minSdk 26. The repo's `minSdk = 33` (`app/android/app/build.gradle.kts:48`) already clears that. None of them work on devices with an **unlocked bootloader**. https://developers.google.com/ml-kit/genai/prompt/android/get-started

| API | Gradle | Stage | Input limit | Languages | Notes |
|---|---|---|---|---|---|
| Summarization | `com.google.mlkit:genai-summarization:1.0.0-beta1` | Beta | **4,000 tokens** (~3,000 English words). Articles must be over 400 characters | **English, Japanese, Korean** | `ARTICLE` or `CONVERSATION` input. Output is 1 to 3 bullets. `setLongInputAutoTruncationEnabled` available. https://developers.google.com/ml-kit/genai/summarization/android |
| Proofreading | `com.google.mlkit:genai-proofreading:1.0.0-beta1` | Beta | **under 256 tokens** | en, ja, fr, de, it, es, ko | Input type `KEYBOARD` or `VOICE`. https://developers.google.com/ml-kit/genai/proofreading/android |
| Rewriting | `com.google.mlkit:genai-rewriting:1.0.0-beta1` | Beta | **under 256 tokens** | en, ja, fr, de, it, es, ko | Styles: Elaborate, Emojify, Shorten, Friendly, Professional, Rephrase. https://developers.google.com/ml-kit/genai/rewriting/android |
| Image description | `com.google.mlkit:genai-image-description:1.0.0-beta1` | Beta | one Bitmap | **English only** | One short description per image. https://developers.google.com/ml-kit/genai/image-description/android |
| Speech recognition | `com.google.mlkit:genai-speech-recognition:1.0.0-alpha1` | **Alpha** | mic, or raw PCM16 mono 16 kHz at real-time pace | Basic mode: en-US plus beta locales including **hi-IN**. Advanced mode: 12 locales, with hi-IN in beta | Basic mode runs on most devices at API 31+. **Advanced (GenAI) mode runs only on Pixel 10 and 11.** https://developers.google.com/ml-kit/genai/speech-recognition/android |
| **Prompt** (custom prompts) | `com.google.mlkit:genai-prompt:1.0.0-beta4` | Beta. Structured output is **Alpha**, prefix caching **Experimental**, system instructions and thinking mode **Beta** | **Input must be under 4,000 tokens.** Avoid outputs over 4K tokens | Not stated on the Prompt pages. Firebase hybrid says **only English and Korean are validated** (**UNCONFIRMED** for Hindi or other Indian languages) | Text, or images plus text. Options: `temperature`, `topK`, `seed`, `candidateCount`, `maxOutputTokens`. `warmup()` available. https://developers.google.com/ml-kit/genai/prompt/android/get-started ; https://firebase.google.com/docs/ai-logic/hybrid/android/get-started |

**Prompt API sub-features:**
- **System instructions:** nano-v3 and later only. Keep them *"under 150 words (about 100–200 tokens)"*. They count against the 4K window. https://developers.google.com/ml-kit/genai/prompt/android/system-instructions
- **Structured output:** Kotlin only. Uses `@Generable` and `@Guide` with KSP and `genai-schema-compiler:1.0.0-alpha1`. Check `isStructuredOutputFeatureAvailable()` at runtime. R8 keep rules are needed. https://developers.google.com/ml-kit/genai/prompt/android/structured-output
- **Thinking mode:** needs **nano-v4 or later**. Set `enableThinking = true` and read `thoughtProcess`. *"Multi-turn conversations aren't currently supported in AICore."* https://developers.google.com/ml-kit/genai/prompt/android/thinking-mode
- **Model selection:** `ModelReleaseStage.STABLE` or `PREVIEW`, and `ModelPreference.FULL` or `FAST`. Google advises falling back to STABLE + FULL. https://developers.google.com/ml-kit/genai/prompt/android/select-model
- **Prefix caching:** text only. Works on a subset of devices. Caches are stored encrypted in the app's private storage. https://developers.google.com/ml-kit/genai/prompt/android/prefix-caching

Google's recommended Prompt use cases: image classification, short translation, guided summarisation, entity extraction, journal prompts, receipt scanning (OCR first), and sentiment classification. https://developers.google.com/ml-kit/genai/prompt/android. Most of a second-brain's per-item work fits that list: tagging a kept page, pulling out dates and actions, a one-line title, or a summary tuned to the reader's syllabus. Long open-ended conversation does not.

---

## 3. Supported devices, and how much of India they cover

### Official list
Source: https://developers.google.com/ml-kit/genai

**Feature APIs** (Summarization, Proofreading, Rewriting, Image Description):

| Brand | Models |
|---|---|
| Google | Pixel 9, 9 Pro, 9 Pro XL, 9 Pro Fold; 10 / 10 Pro / 10 Pro XL / 10 Pro Fold; 11 / 11 Pro / 11 Pro XL / 11 Pro Fold |
| Samsung | Galaxy S25, S25+, S25 Ultra; S26, S26+, S26 Ultra; Z Fold7, Z Flip8, Z Fold8, Z Fold8 Ultra, Z TriFold |
| vivo | X200, X200 FE, X200 Pro, X200T, X300, X300 Pro, X Fold3 Pro, X Fold5, T4 Ultra |
| iQOO | 13, 15 |
| OnePlus | 13, 13s, 15, 15R |
| OPPO | Find N5, Find X8, Find X8 Pro, Find X9, Find X9 Pro; Reno 14 Pro 5G, Reno 15 Pro 5G, Reno 15 Pro Mini 5G, Reno 15 Pro Max 5G |
| Xiaomi | 14T Pro, 15, 15 Ultra, 15T, 15T Pro, 17, 17 Ultra, Pad Mini |
| POCO | F7 Ultra, F8 Pro, F8 Ultra, X7 Pro, X8 Pro |
| realme | GT 7 Pro, GT 7T |
| Honor | 400 Pro, Magic 7, Magic 7 Pro, Magic 8 Pro, Magic V5 |
| Motorola | Razr 60 Ultra, Razr Ultra 2025, Signature |
| Lenovo | Idea Tab Pro Gen 2, Legion Tab Gen 5 (8.8") |
| Sharp | AQUOS R11 |
| Sony | Xperia 1 VIII |

**Prompt API by model version:**

| Version | Devices |
|---|---|
| **nano-v2** | Honor Magic V5 / 7 / 7 Pro; iQOO 13; Moto Razr 60 Ultra / Razr Ultra 2025; OnePlus 13 / 13s; OPPO Find N5; POCO F7 Ultra / F8 Pro / F8 Ultra / X7 Pro / X8 Pro; realme GT 7 Pro; Samsung Z Fold7 / Z TriFold; vivo X200 FE / T4 Ultra; Xiaomi 14T Pro / 15 / 15 Ultra / 15T / 15T Pro / 17 / 17 Ultra / Pad Mini |
| **nano-v3** | Pixel 9 and 10 series; Galaxy S26 series; OnePlus 15 / 15R; OPPO Find X8 / X9 and Reno 14 / 15 Pro family; vivo X200 / X200 Pro / X200T / X300 / X300 Pro; iQOO 15; Honor Magic 8 Pro; Moto Signature; Sharp AQUOS R11; Sony Xperia 1 VIII; Lenovo tablets; realme GT 7T |
| **nano-v4** | Pixel 11 series; Galaxy Z Flip8 / Fold8 / Fold8 Ultra |

**Discrepancy:** the Galaxy S25 series is on the feature-API list but **not in the Prompt API version lists I retrieved.** This is **UNCONFIRMED**. Re-check the page, or test on a device, before assuming the Prompt API runs on an S25.

Two consequences:
- **Capability depends on the version.** System instructions need v3 or later. Thinking needs v4. Google says the Prompt API *"currently performs best on the Pixel 10 device series"* (at alpha). https://developer.android.com/blog/posts/ml-kit-s-prompt-api-unlock-custom-on-device-gemini-nano-experiences
- **Some mid-range phones qualify.** The cheapest supported phone sold in India is probably the **POCO X7 Pro**: launched at Rs 27,999, now about Rs 23,999. https://www.fonearena.com/blog/443914/poco-x7-pro-price-india-specifications.html ; https://www.91mobiles.com/index.php/poco-x7-pro-price-in-india. The vivo T4 Ultra and OPPO Reno Pro models are also upper mid-range. The list does **not** include the Galaxy A or M series, Redmi Note, OnePlus Nord, Nothing, or most vivo Y and T phones. Those are the bulk of Indian volume.

### Share of the install base
- **No official Google figure exists** for Nano's share of the install base, worldwide or in India. **UNCONFIRMED.**
- A secondary blog claims Nano runs on *"more than 140 million devices as of 21 July 2026"*. It cites no Google source. **UNCONFIRMED.** https://ecorpit.com/gemini-intelligence-hardware-floor-android-ai-fallback-2026/
- Another blog estimates Nano-4-capable devices at *"roughly 1-3% of the active Android install base"*. It has no stated method and gets some device versions wrong. **UNCONFIRMED.** https://www.ninetwothree.co/blog/gemini-nano-4-device-support
- Google's own consumer "Gemini Intelligence" features require Nano v3 or later, a flagship chip and 12 GB+ RAM. That signals Google treats only the top tier as fully capable. https://9to5google.com/2026/05/15/gemini-intelligence-android-spec-requirements/

**India data points:**
- Phones at Rs 30,000 and above were **22% of 2025 shipments**. That segment includes iPhones, which cannot use Nano.
- vivo had a 20% unit share and OPPO 13%.
- 47% of phones used MediaTek and 29% used Qualcomm.
- Source: https://www.gsmarena.com/counterpoint_1_in_5_smartphones_shipped_in_india_in_2025_were_premium_models-news-71366.php

**My estimate (UNCONFIRMED; inference, not data):**
1. Only premium Android phones launched from about Q4 2024 qualify.
2. Premium Android is likely under 20% of 2025 shipments once iPhones are removed.
3. The list covers only part of premium Android.
4. Phones in use span 3 to 4 years of shipments.

Together that suggests about **2 to 5% of Android phones in use in India today**, rising perhaps one to three points a year. GMAT and GRE aspirants probably skew toward higher-end phones, but I have no data on that.

---

## 4. Download: who downloads it, how big, over which network

- **AICore owns distribution and updates.** *"You don't need to worry about downloading or updating large models over the network, nor impact on your app's disk and runtime memory budget."* Downloads go through Private Compute Services. https://developer.android.com/ai/gemini-nano
- **The model is shared across apps.** If another app or a system feature already pulled it, your status is `AVAILABLE` at once. *"Only one model is stored per device."* https://firebase.google.com/docs/ai-logic/hybrid/android/get-started ; https://developers.google.com/ml-kit/genai
- **Your app can trigger the download.**
  - On `FeatureStatus.DOWNLOADABLE`, call `download()` (Prompt API, a Flow of `DownloadStatus`) or `downloadFeature(DownloadCallback)` (feature APIs).
  - For the feature APIs, the first inference request can also trigger it.
  - If the base model is already present, a feature only fetches a small LoRA adapter, which is quick.
  - Sources: https://developers.google.com/ml-kit/genai/prompt/android/get-started ; https://developers.google.com/ml-kit/genai/summarization/android
  - **The Firebase hybrid SDK does not download automatically.** You have to check and download early. https://firebase.google.com/docs/ai-logic/hybrid/android/get-started
- **Status values:**
  - `UNAVAILABLE`: not supported, *or the device hasn't fetched the latest configuration yet*.
  - `DOWNLOADABLE`, `DOWNLOADING`, `AVAILABLE`.
  - Right after setup, a reset or an AICore reinstall, expect `601-BINDING_FAILURE` or `606-FEATURE_NOT_FOUND` for a while.
  - Sources: https://developers.google.com/ml-kit/genai/prompt/android/get-started ; https://developers.google.com/ml-kit/genai/summarization/android
- **Size: UNCONFIRMED.** Google publishes no figure. The Developer Preview page says only *"Models are relatively large"*. Press reports: AICore at about 1 GB once Nano is downloaded in 2024 (https://www.sammobile.com/?p=16589751), about 3 GB of storage (https://www.notebookcheck.net/OnePlus-13-Update-brings-Gemini-Nano-for-on-device-AI-capabilities.946878.0.html), and 7 to 12 GB during updates while the old version is kept (https://www.webpronews.com/androids-aicore-mystery-how-googles-ai-backbone-swells-storage-and-what-flagship-owners-need-to-know/). The error `NOT_ENOUGH_DISK_SPACE (501)` exists for this case. https://developers.google.com/android/reference/kotlin/com/google/mlkit/genai/common/GenAiException.ErrorCode
- **Wi-Fi only: UNCONFIRMED for production.** The Developer Preview page says downloads *must* happen over Wi-Fi. https://developers.google.com/ml-kit/genai/aicore-dev-preview. The production ML Kit pages say nothing about network type. For comparison, Chrome's equivalent explicitly needs an unmetered connection. https://developer.chrome.com/docs/ai/prompt-api. Plan as if a multi-GB download may wait for Wi-Fi or stall on mobile data, and show progress honestly. This matters in India, where many readers use mobile data only. **Test this on a device.**

---

## 5. Quotas, background use, errors

- **Short-term per-app quota:** too many calls returns `BUSY (9)`. Google says to retry with exponential backoff.
- **Long-term quota:** `PER_APP_BATTERY_USE_QUOTA_EXCEEDED (27)`, *"A long-duration (for example per-day) quota… Use of AICore from this app has been restricted to preserve battery."*
- **No numeric limits are published.** **UNCONFIRMED.** The terms add that *"Google may enforce rate limits."*
- **Foreground only:** *"GenAI API inference is permitted only when the app is the top foreground application."* Background calls, *including through a foreground service*, return `BACKGROUND_USE_BLOCKED (30)`. Older SDKs returned `BUSY` for the same case, so handle both.
- **Untested for Nogging:**
  - Whether the **assistant overlay** from ADR-0114 (a `VoiceInteractionSession`), the **Quick Settings tile** flow from ADR-0112, or the **share-target review** count as "top foreground application" is **UNCONFIRMED**. A full-screen activity of ours should count. The assist overlay is the one to test first.
  - Any **AppFunctions** or **Gemini-calling-our-app** path would run while Gemini is on top, so it would be blocked. That is my inference.
- **Safety and policy errors:**
  - `REQUEST_PROCESSING_ERROR (4)`, `RESPONSE_GENERATION_ERROR (15)` and `RESPONSE_PROCESSING_ERROR (11)` mean a safety filter blocked the request or response.
  - When streaming, 11 and 15 can cut a response off mid-stream. Google says *"Consider removing the result entirely from your app's UI when this occurs."*
  - The terms forbid attempts to bypass these filters.
- **Size errors:** `REQUEST_TOO_LARGE (12)`, `REQUEST_TOO_SMALL (-100)`.
- **Other errors:** `AICORE_INCOMPATIBLE (-101)`, `NEEDS_SYSTEM_UPDATE (604)`, `NOT_ENOUGH_DISK_SPACE (501)`, `CANCELLED (7)`, and the structured-output codes from `-104` to `-106`.
- Sources: https://developers.google.com/ml-kit/genai ; https://developers.google.com/android/reference/kotlin/com/google/mlkit/genai/common/GenAiException.ErrorCode ; https://developers.google.com/ml-kit/genai-terms

---

## 6. Latency

The only published numbers are for Pixel 9 with prefix caching:

| Request | Without cache | With cache hit |
|---|---|---|
| 300-token prefix + 50-token suffix | **0.82 s** | **0.45 s** |
| 1,000-token prefix + 100-token suffix | **2.11 s** | **0.5 s** |

Source: https://developers.google.com/ml-kit/genai/prompt/android/prefix-caching

Other figures:
- First inference after loading *"might take about a minute"*. That figure is for preview models in the Developer Preview. `warmup()` exists to hide the load time. https://developers.google.com/ml-kit/genai/aicore-dev-preview ; https://developers.google.com/ml-kit/genai/prompt/android/get-started
- *"LLM inference speeds are heavily dependent on the output length."* https://developers.google.com/ml-kit/genai/prompt/android/prompt-design
- Kakao's on-device image check runs *"in seconds on the device."* https://android-developers.googleblog.com/2025/10/kakao-mobility-uses-gemini-nano-on.html
- Nano 4 E2B is said to be about 3x faster than E4B, and Nano 4 up to 4x faster than earlier versions. https://android-developers.googleblog.com/2026/04/AI-Core-Developer-Preview.html

**Tokens per second on non-Pixel devices (MediaTek or Snapdragon): UNCONFIRMED.** Nothing is published. Measure on the actual target phones.

---

## 7. Cost

- **No per-call cost.** Inference runs on the device, so *"no additional server cost"*. https://developers.google.com/ml-kit/genai
- **The terms do not mention fees.** https://developers.google.com/ml-kit/genai-terms
- **The reader pays in other ways:** battery (hence the battery quota), storage (GBs, shared with other apps), and the one-time download data.
- **A cloud fallback through Firebase AI Logic is billed** on Gemini cloud pricing. I did not retrieve those prices. The hybrid page links to them. https://firebase.google.com/docs/ai-logic/hybrid/android/get-started

---

## 8. Terms and Play policy

**ML Kit GenAI Additional Terms** (last modified 14 May 2025). https://developers.google.com/ml-kit/genai-terms
- **18+:** the developer must be 18 or older, and the APIs may not be used in apps *"directed towards or is likely to be accessed by individuals under the age of 18."* This is a hard constraint on the audience: fine for GMAT, GRE, CAT and UPSC; a conflict for JEE, NEET or school-board content.
- **No production use of "Preview" or "Experimental Access" services.** That covers Developer Preview models and `ModelReleaseStage.PREVIEW`.
- **No medical advice or clinical use.** This matters for a whole-life assistant.
- **No reverse engineering or model extraction.** No building competing products.
- **The Generative AI Prohibited Use Policy applies.** No bypassing the safety filters.
- **You must inform users about Google's processing of metrics data.**

**Data that ML Kit sends to Google:**
- Device info, app package and version, per-installation identifiers, latency, API config, input and output *sizes*, error codes, and configured languages.
- Used for diagnostics and usage analytics. *"ML Kit does not transfer this data to third-parties"*. Sent over HTTPS.
- https://developers.google.com/ml-kit/android-data-disclosure
- The app already ships ML Kit text recognition (`app/android/app/build.gradle.kts:141`), so a similar disclosure may already be in the Play Data safety form. Check that it covers the GenAI-specific identifiers.

**Play Data safety:** data *"only processed locally on the user's device"* and *"not sent off device does not need to be disclosed."* https://support.google.com/googleplay/android-developer/answer/10787469?hl=en. So the prompt and response content stays off the form, but ML Kit's own metrics above do not.

**Play AI-Generated Content policy:**
- Apps that generate content from user prompts, including conversational chatbots, must provide **in-app reporting or flagging of offensive AI output without leaving the app**, and must prevent Restricted Content. https://support.google.com/googleplay/android-developer/answer/13985936?hl=en
- The 2023 announcement exempted *"limited scope AI apps"*, such as summarising non-AI content. https://9to5google.com/2023/10/25/google-play-gen-ai-policy/. **Whether that exemption still stands is UNCONFIRMED**; the current page does not mention it.
- A whole-life assistant you can talk to is clearly in scope, so it needs a report button.

---

## 9. Kotlin API shape

ML Kit GenAI has **two styles**:
- **Feature APIs** use `ListenableFuture` with a builder: `checkFeatureStatus().await()`, `downloadFeature(DownloadCallback)`, `runInference(...)`.
- **Prompt and Speech** use coroutines and Flow: `checkStatus()`, `download(): Flow<DownloadStatus>`, `generateContent()`, `generateContentStream()`.

### 9.1 Prompt API: status, download, generate (from Google's docs)
Source: https://developers.google.com/ml-kit/genai/prompt/android/get-started

```kotlin
// implementation("com.google.mlkit:genai-prompt:1.0.0-beta4")
val model = Generation.getClient()          // or Generation.getClient(generationConfig { modelConfig = modelConfig { releaseStage = ModelReleaseStage.STABLE; preference = ModelPreference.FAST } })

when (model.checkStatus()) {
    FeatureStatus.UNAVAILABLE  -> { /* not supported, or config not fetched yet */ }
    FeatureStatus.DOWNLOADABLE -> model.download().collect { s ->
        when (s) {
            is DownloadStatus.DownloadStarted  -> {}
            is DownloadStatus.DownloadProgress -> s.totalBytesDownloaded
            DownloadStatus.DownloadCompleted   -> {}
            is DownloadStatus.DownloadFailed   -> s.e
        }
    }
    FeatureStatus.DOWNLOADING  -> {}
    FeatureStatus.AVAILABLE    -> {}
}

model.warmup()  // optional

val res = model.generateContent(
    generateContentRequest(TextPart(prompt)) {
        temperature = 0.2f; topK = 10; seed = 7; candidateCount = 1; maxOutputTokens = 128
    }
)
val text = res.candidates[0].text

// streaming
model.generateContentStream(prompt).collect { chunk -> chunk.candidates[0].text }

// multimodal
model.generateContent(generateContentRequest(ImagePart(bitmap), TextPart("Title this screenshot in 6 words.")) { maxOutputTokens = 20 })
```

### 9.2 Structured output (Alpha)
Source: https://developers.google.com/ml-kit/genai/prompt/android/structured-output

```kotlin
// ksp("com.google.mlkit:genai-schema-compiler:1.0.0-alpha1")
@Generable data class Extracted(
    @Guide(description = "Dates mentioned, ISO-8601") val dates: List<String>,
    @Guide(description = "Exam concepts named") val concepts: List<String>,
)
val typed = generateTypedContentRequest(
    generateContentRequest = GenerateContentRequest.Builder(TextPart(text)).build(),
    outputClass = Extracted::class,
)
val out: Extracted? = model.generateContent(typed).candidates.firstOrNull()?.response
```

**Repo note:** rule 3 says the core owns the logic. The schema and the meaning of `dates` and `concepts` should come from the core, not from a Kotlin data class. See §10.

### 9.3 Feature API: Summarization
Source: https://developers.google.com/ml-kit/genai/summarization/android

```kotlin
val summarizer = Summarization.getClient(
    SummarizerOptions.builder(context)
        .setInputType(InputType.ARTICLE)
        .setOutputType(OutputType.THREE_BULLETS)
        .setLanguage(Language.ENGLISH)
        .build())
if (summarizer.checkFeatureStatus().await() == FeatureStatus.DOWNLOADABLE)
    summarizer.downloadFeature(object : DownloadCallback { /* onDownloadStarted/Progress/Completed/Failed */ })
summarizer.runInference(SummarizationRequest.builder(text).build()) { chunk -> /* stream */ }
summarizer.close()
```

### 9.4 Speech recognition (Alpha)
Source: https://developers.google.com/ml-kit/genai/speech-recognition/android

```kotlin
val rec = SpeechRecognition.getClient(speechRecognizerOptions {
    locale = Locale("hi", "IN"); preferredMode = SpeechRecognizerOptions.Mode.MODE_ADVANCED })
if (rec.checkStatus() == FeatureStatus.AVAILABLE)
    rec.startRecognition(speechRecognizerRequest { audioSource = AudioSource.fromMic() })
       .collect { r -> /* partial → final text */ }
rec.stopRecognition(); rec.close()
```

### 9.5 Firebase hybrid with cloud fallback (Experimental)
Source: https://firebase.google.com/docs/ai-logic/hybrid/android/get-started

```kotlin
@OptIn(PublicPreviewAPI::class)
val model = Firebase.ai(backend = GenerativeBackend.googleAI())
    .generativeModel(modelName = "gemini-…-flash",
        onDeviceConfig = OnDeviceConfig(mode = InferenceMode.PREFER_ON_DEVICE))
```

This would route cloud traffic through *our* Firebase project, which implies our key and our bill. That contradicts ADR-0070's reader's-own-key approach. A cleaner fit is the core choosing between "local Nano" and "reader's endpoint" itself (§10).

### 9.6 Illustrative bridge for this repo (not from Google, not tested)
How a Flutter MethodChannel could carry a request the core built, following ADR-0070's "core builds the call, surface executes it" pattern:

```kotlin
// MainActivity: "nano.status" -> String, "nano.download" -> EventChannel progress, "nano.run" -> String
"nano.run" -> scope.launch {
    val req = JSONObject(call.argument<String>("request")!!)   // built by brain_wire, like ai::explain
    try {
        val r = model.generateContent(generateContentRequest(TextPart(req.getString("prompt"))) {
            temperature = req.getDouble("temperature").toFloat()
            maxOutputTokens = req.getInt("max_tokens")
            seed = req.optInt("seed", 0)
        })
        result.success(JSONObject().put("text", r.candidates[0].text).toString())  // -> brain_wire::ai::answer
    } catch (e: GenAiException) {
        result.success(JSONObject().put("error", e.errorCode).toString())          // core decides: backoff, fall back, drop
    }
}
```

---

## 10. How this fits the repo's rules (observations only, nothing changed)

- **Rule 3, the core owns the logic.** Nano is an *executor*, the same role as the HTTP call in ADR-0070. It slots in as another "dialect" next to the existing ones in `crates/wire/src/ai.rs` (`Dialect`, `explain`, `capture_note`, `draft_cards`, `answer`):
  - The core builds the prompt, the options and any output schema as JSON.
  - Kotlin calls ML Kit.
  - The text goes back to `answer` for the core to judge.
  - ADR-0027 ("perception at the edge, meaning in the core") already gives the reasoning for platform models.
- **The browser extension.** The WASM core cannot reach AICore. Chrome has its own on-device Prompt API (`LanguageModel.availability()`, `create()`, `prompt()`), and the core-built request could target it too.
  - Chrome's API runs on desktop Chrome only (Windows, macOS 13+, Linux, Chromebook Plus), **not Android**.
  - It needs 22 GB free disk, a GPU with more than 4 GB VRAM *or* 16 GB RAM and 4+ cores, and an unmetered download.
  - Languages: en, ja, es, de, fr.
  - https://developer.chrome.com/docs/ai/prompt-api
- **Rule 4, nothing captured without a tap.** Running inference is not capture. But a multi-GB model download triggered from our app is a significant action, and Google says the app may start it. Asking in context ("Download the on-device model, about N GB, Wi-Fi recommended") fits the existing consent pattern. Whether that consent needs its own op (like `*Allowed`) is a product and ADR question, not a research one.
- **Foreground only** rules Nano out of the planned "Sunday review", resurfacing and notification-catch background jobs (tasks 17 and 18 in the parent's list). Those would need the reader's key, a hosted tier, or to wait until the app is opened.
- **No multi-turn and about 4K tokens.** A Jarvis-like assistant on Nano means the core does retrieval and memory (the op log and projections) and sends Nano short, focused, single-turn prompts. Prompt design guidance supports this: chain small calls rather than ask for multi-step reasoning. https://developers.google.com/ml-kit/genai/prompt/android/prompt-design
- **Indian languages are a gap.**
  - Summarization: en / ja / ko only.
  - Proofreading and Rewriting: 7 languages, no Indian ones.
  - Image description: English only.
  - Prompt API: only en and ko are validated per Firebase.
  - Speech: Hindi in beta only.
  - Nano 4 claims 140+ languages, but runs on very few devices.
- **iOS later (UNCONFIRMED; from general knowledge, the docs page did not render).** Apple's on-device equivalent is the Foundation Models framework (iOS 26+, Apple Intelligence devices only, `SystemLanguageModel.default.availability`). https://developer.apple.com/documentation/foundationmodels

---

## UNCONFIRMED items

- Model download size. Only press estimates of about 1 to 3 GB, with spikes reported to 7 to 12 GB.
- Whether production downloads are Wi-Fi only. Wi-Fi is documented only for the Developer Preview.
- Numeric quota limits. None are published.
- Nano's share of the install base, worldwide or in India. My estimate of 2 to 5% in India is inference.
- Latency on non-Pixel devices.
- Whether the Galaxy S25 series supports the Prompt API. It is on the feature list but missing from the Prompt version lists I saw.
- Prompt API quality in Hindi and other Indian languages.
- Whether ADR-0114's assistant overlay counts as "top foreground application".
- Whether the Play AI-content "limited scope" exemption still applies.
- The "140M devices" claim.
- iOS Foundation Models details.