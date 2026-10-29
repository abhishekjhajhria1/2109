# Research: Pixel Screenshots' on-device model, and what Samsung, Nothing, OnePlus and Apple use (as of 20 Oct 2026)

Nothing in `/home/user/2109` was edited, committed or pushed.

## Summary

- **Pixel Screenshots is no longer on-device only.** It launched in 2024 on the Pixel 9 running Gemini Nano with Multimodality on the phone. In June 2026, version 1.26.134.11 changed its setting from "Search your screenshots with on-device AI" to "Search your screenshots with AI". Google's help page now says the data is protected in a secure, isolated environment "on your device or in the cloud". [Droid Life, 18 Jun 2026](https://www.droid-life.com/?p=321834), [MakeUseOf, 18 Jun 2026](https://www.makeuseof.com/google-pixel-screenshots-removes-on-device-processing/), [Pixel Phone Help](https://support.google.com/pixelphone/answer/15312581)
- **The model still arrives the way the owner saw.** It downloads on first use over Wi-Fi only. Android AICore (a system service) holds it and Private Compute Services fetches it. [Pixel Phone Help](https://support.google.com/pixelphone/answer/15312581), [Android Developers: Gemini Nano](https://developer.android.com/ai/gemini-nano)
- **Other apps can use the same model.** Google's ML Kit GenAI APIs give any app access to Gemini Nano on supported phones. There are three catches:
  - **Foreground only.** A call from the background, even from a foreground service, returns `BACKGROUND_USE_BLOCKED`.
  - **Per-app limits.** AICore enforces a short-term quota and a long-term (for example daily) battery quota.
  - **Limited phones.** Only certain phones are supported. [ML Kit GenAI](https://developers.google.com/ml-kit/genai)
- **The others:**
  - Samsung's S26 screenshot sorting: where it runs and which model it uses is UNCONFIRMED.
  - Nothing Essential Space: runs in the cloud and Nothing does not name the model.
  - OnePlus Plus Mind: a mix of on-device and OnePlus's "Private Computing Cloud", no model named.
  - Apple: an on-device model of about 3B parameters that developers can call, with Private Cloud Compute behind it.

## 1. Google Pixel Screenshots

### Model and how it is delivered

| Item | Finding | Source |
|---|---|---|
| Model at launch | Gemini Nano with Multimodality on the Tensor G4 chip (Pixel 9). Google called the G4 "the first processor to run Gemini Nano with Multimodality". | [Android Authority](https://androidauthority.com/gemini-ai-google-pixel-3392146), [DeepMind Nano page](https://deepmind.google/technologies/gemini/nano/?hl=he), [Google Store](https://store.google.com/intl/en/ideas/articles/pixel-screenshots) |
| Which Nano version | The ML Kit device list puts the Pixel 9 and 10 on `nano-v3` and the Pixel 11 on `nano-v4`. That Screenshots itself uses the same build is UNCONFIRMED. Google's help page does not name a model. | [ML Kit GenAI](https://developers.google.com/ml-kit/genai), [Pixel Phone Help](https://support.google.com/pixelphone/answer/15312581) |
| Delivery | Downloaded on first use, Wi-Fi only. Without Wi-Fi a "Download Paused" card appears. Some AI features stay off until the download finishes. The app also needs current versions of Android AICore, Private Compute Services, Pixel Screenshots and Android System Intelligence. | [Pixel Phone Help](https://support.google.com/pixelphone/answer/15312581) |
| AICore's role | AICore has no direct internet access. Every request, including model downloads, goes through the open-source Private Compute Services app. AICore keeps no record of inputs or outputs. | [Android Developers](https://developer.android.com/ai/gemini-nano) |
| Size | Google publishes no figure for the Screenshots model. AICore takes about 7 GB on a Pixel and rises to about 11-12 GB during an update, because the old and new models are kept together for up to 3 days. All of these figures come from secondary sources, so treat them as UNCONFIRMED. | [Tech Advisor](https://www.techadvisor.com/article/3094321/free-up-to-7gb-on-your-pixel-phone.html), [Digital Trends](https://www.digitaltrends.com/phones/google-finally-explains-why-android-aicore-keeps-eating-your-storage-and-it-actually-makes-a-lot-of-sense/), [WebProNews](https://www.webpronews.com/androids-aicore-mystery-how-googles-ai-backbone-swells-storage-and-what-flagship-owners-need-to-know/) |
| Throughput at launch | About 15 screenshots a day were processed automatically. The rest waited until the phone was idle and charging, unless the user opened the app. One write-up estimates 15-20 seconds per image, which is UNCONFIRMED. | [Android Authority](https://www.androidauthority.com/pixel-screenshots-throttle-3472066), [jasondeegan.com](https://jasondeegan.com/?p=901) |
| Processing controls today | "Process now" works on chosen screenshots. Background processing while charging needs "Allow background usage". There is a "Process over cellular" toggle. | [Pixel Phone Help](https://support.google.com/pixelphone/answer/15312581) |

### Phones, languages and countries

- **Phones:** Pixel 9, 9 Pro, 9 Pro XL and 9 Pro Fold; the Pixel 10 and Pixel 11 series, Pro and Fold models included. Not the Pixel 8 or the A-series. [Pixel Phone Help](https://support.google.com/pixelphone/answer/15312581), [Android Central](https://androidcentral.com/apps-software/how-to-use-the-pixel-screenshots-app-on-the-google-pixel-9)
- **Languages:** English, German and Japanese.
- **Countries:** Australia, Canada, Germany, India, Ireland, Japan, Malaysia, Singapore, the UK and the US.
- **Account:** a valid Google Account is required. [Pixel Phone Help](https://support.google.com/pixelphone/answer/15312581)
- **Older Pixels:** whether the cloud path will bring the app to them is speculation. [MakeUseOf](https://www.makeuseof.com/google-pixel-screenshots-removes-on-device-processing/)

### Features that need the AI setting

These need "Search your screenshots with AI" turned on:

- titles and summaries
- suggested actions
- natural-language search with action chips
- suggestions for which collection to add a screenshot to
- notes and reminders

[Pixel Phone Help](https://support.google.com/pixelphone/answer/15312581)

What it pulls out of a screenshot:

- **Facts:** a restaurant's address, or the items and prices on a receipt.
- **Metadata:** the source app or website, saved at capture time (links, app names, timestamp). [Google Store](https://store.google.com/intl/en/ideas/articles/pixel-screenshots), [9to5Google](https://9to5google.com/2024/07/26/some-questions-about-pixel-screenshots-gemini-integration-ask-photos-overlap/)
- **Dates:** can be turned into reminders or Calendar entries. [Android Central](https://androidcentral.com/apps-software/how-to-use-the-pixel-screenshots-app-on-the-google-pixel-9)
- **Tickets and cards:** can go into Google Wallet, added in a December 2024 update, along with automatic categorisation. [Neowin](https://www.neowin.net/news/december-pixel-feature-drop-expands-geminis-and-camera-capabilities/)

Other related features:

- **Answering questions:** the 2024 setup text said the app will "answer your questions about the information in them". [9to5Google](https://9to5google.com/2024/07/26/some-questions-about-pixel-screenshots-gemini-integration-ask-photos-overlap/) A Gemini extension ("use Screenshots") can find screenshots and open collections. [MobileSyrup](https://mobilesyrup.com/2024/10/16/google-screenshot-app-gemini-extension/), [9to5Google](https://9to5google.com/2024/12/03/gemini-app-utilities-extension/) The current help page does not list question-answering, so whether it still exists is UNCONFIRMED.
- **Suggestions in other apps:** saved screenshots can feed suggestions into Gboard's autofill bar in apps such as YouTube Music and Maps. [Pixel Phone Help](https://support.google.com/pixelphone/answer/15312581)
- **Collections:** these are manual. AI only suggests which collection to use. [Pixel Phone Help](https://support.google.com/pixelphone/answer/15312581)

### What works without the model

- The app can be used without AI as a screenshot viewer. [9to5Google](https://9to5google.com/2024/07/26/some-questions-about-pixel-screenshots-gemini-integration-ask-photos-overlap/)
- Turning AI off offers "Delete all AI summaries and metadata". [Pixel Phone Help](https://support.google.com/pixelphone/answer/15312581)
- Whether plain OCR or text search still works with AI off, or uses ML Kit, is **UNCONFIRMED**. No Google source says. [search summary of Slashdot, Droid Life](https://tech.slashdot.org/story/24/08/13/208224/google-makes-your-pixel-screenshots-searchable-with-recall-like-ai-feature)
- For comparison, ML Kit Text Recognition v2 is available to any app. It covers Latin, Devanagari, Chinese, Japanese and Korean. The model can be bundled into the app (about 4 MB per script per architecture) or downloaded through Play Services (about 260 KB). [ML Kit Text Recognition v2 (Android)](https://developers.google.com/ml-kit/vision/text-recognition/v2/android)

### Privacy, and what leaves the phone

- **At launch:** fully on-device, and only for screenshots the user took. It does not capture the screen on its own, which is how it differs from Microsoft's Recall. [AlternativeTo](https://alternativeto.net/news/2024/8/google-launches-pixel-screenshots-an-ai-powered-on-device-search-for-user-captured-images), [TechRadar](https://www.techradar.com/computing/software/googles-new-pixel-screenshots-takes-an-active-and-safe-approach-to-organizing-your-digital-life)
- **Now:** data is "protected in a secure, isolated environment on your device or in the cloud" and "isn't shared with apps or Google" without permission. Google does not say which features run where. [Pixel Phone Help](https://support.google.com/pixelphone/answer/15312581), [Droid Life](https://www.droid-life.com/?p=321834)
- **The rollout was quiet.** No Google announcement could be found. An Android Authority writer turned the feature off over it. [Android Authority, 24 Jun 2026](https://www.androidauthority.com/google-made-me-turn-off-pixel-screenshots-3680197/) (the page was blocked to me; this is from the search summary)
- **The app still works offline**, so on-device processing remains in some form. [Droid Life](https://www.droid-life.com/?p=321834)
- **The cloud side is probably Google's Private AI Compute. This is UNCONFIRMED.** Press reports link the two, but Google has not said so for Screenshots. [Digital Trends](https://www.digitaltrends.com/phones/google-is-giving-pixel-screenshots-a-cloud-ai-boost-while-keeping-your-data-private/), [Squared Tech](https://www.squaredtech.co/pixel-screenshots-adds-cloud-ai-new-features-but-less-private)
- **What Private AI Compute is** (announced 11 Nov 2025):
  - It runs Gemini models on Google's TPUs inside "Titanium Intelligence Enclaves".
  - Phones connect to it with remote attestation and encryption.
  - Google says the data is accessible "only to you … not even Google".
  - Its first uses were Magic Cue and Recorder.
  - Calls to it appear in the Network Usage log in Android System Intelligence.

  [Google blog](https://blog.google/technology/ai/google-private-ai-compute/), [9to5Google](https://9to5google.com/2025/11/11/google-private-ai-compute-pixel/), [technical brief](https://services.google.com/fh/files/misc/private_ai_compute_technical_brief.pdf)
- **Pixel 11 (12 Aug 2026):** the Tensor G6 "runs the latest Gemini Nano model". The launch post does not mention Screenshots. [Google blog](https://blog.google/products-and-platforms/devices/pixel/google-pixel-11-pro-xl/)

## 2. Getting the same model into another app

**On Android, through ML Kit GenAI and AICore.** [ML Kit GenAI](https://developers.google.com/ml-kit/genai), [Android Developers](https://developer.android.com/ai/gemini-nano)

- **APIs available:**
  - Summarization, Proofreading, Rewriting, Image description (Beta)
  - Prompt, with text or text plus image (Beta)
  - Speech recognition (Alpha)
- **Prompt API sub-features:**
  - system instructions and thinking mode (Beta)
  - structured output (Alpha)
  - prefix caching (Experimental)
- **The model is shared.** AICore downloads and updates it, and it does not count against the app's size.
- **Phones:**
  - `nano-v2`: some Samsung, OnePlus, Xiaomi, vivo, Motorola and other phones.
  - `nano-v3`: Pixel 9 and 10, plus some Samsung, OnePlus, Sony and other phones.
  - `nano-v4`: Pixel 11, Galaxy Z Flip8 and Z Fold8.
- **Limits:**
  - Inference only while the app is the top foreground app.
  - A per-app quota (`BUSY`) and a long-term battery quota (`PER_APP_BATTERY_USE_QUOTA_EXCEEDED`). No numbers are published.
- **Fallback:** for unsupported phones Google recommends Firebase AI Logic's Hybrid API, which routes to Gemini in the cloud.

**Shipping our own model.** Gemma 3n E2B and E4B are open models that take text, image and audio and run through LiteRT-LM on Android. Reported figures are about 2-3 GB of RAM and a quantised file of about 3 GB; these numbers are UNCONFIRMED. [DeepMind Gemma 3n](https://deepmind.google/models/gemma/gemma-3n/), [HF model card](https://huggingface.co/google/gemma-3n-E2B-it-litert-lm/blob/refs%2Fpr%2F2/README.md) Gemma 4 E2B and E4B (Apache 2.0, release log dated 31 Mar 2026) also take text, image and audio. [ai.google.dev release log](https://ai.google.dev/gemma/docs/releases?hl=it), [DataLearner](https://www.datalearner.com/en/ai-models/pretrained-models/gemma-4-e2b)

**In the browser.** Chrome's built-in Prompt API runs Gemini Nano with image and audio input, and extensions can use it. It runs only on desktop Windows, macOS, Linux and Chromebook Plus, **not Android**. It needs at least 22 GB free disk, more than 4 GB of VRAM (or 16 GB RAM and 4 cores), and accepts English, Japanese, Spanish, German and French. [Chrome Prompt API](https://developer.chrome.com/docs/ai/prompt-api)

## 3. What other phone makers do

| Vendor and feature | What it does with screenshots | Model | Where it runs | Sources |
|---|---|---|---|---|
| **Samsung Galaxy S26** (One UI 8.5, launched 25 Feb 2026): screenshot sorting in Gallery, Now Nudge, Now Brief | Tags screenshots in Gallery (receipts, coupons, boarding passes, chats, QR codes, directions), with "go to source". Now Nudge surfaces photos, places and numbers inside messaging apps, WhatsApp included. | Not named. Gemini and Perplexity are selectable agents. Gemini Nano is in Samsung phones per ML Kit's list, but its use for screenshots is UNCONFIRMED. | Samsung's Personal Data Engine is on-device and encrypted with KEEP and Knox Vault. Where the screenshot sorting runs is **UNCONFIRMED**. A "Process data only on device" setting exists, and some features then stop working. | [Samsung newsroom](https://samsungmobilepress.com/articles/samsung-unveils-galaxy-s26-series-intuitive-galaxy-ai), [9to5Google](https://9to5google.com/2026/02/25/samsung-is-cloning-pixel-features-for-the-galaxy-ai-suite-on-s26/), [Android Authority](https://www.androidauthority.com/samsung-galaxy-s26-screenshot-analyzer-3643057), [Samsung Gallery help](https://www.samsung.com/us/support/answer/ANS10010350/), [9to5Google on-device toggle](https://9to5google.com/2025/02/20/how-to-turn-on-galaxy-ai-on-device-processing/), [AT&T](https://www.att.com/device-support/article/139921/samsung/s25-edge/) |
| **Nothing Essential Space** (Phone 3a onward) | The Essential Key takes a screenshot, or a screenshot with a voice note. It pulls out dates, to-dos and reminders, and adds time, date and location. Cloud backup was added in 2026 on Google Cloud. | **Not disclosed** (UNCONFIRMED). | **Cloud.** Nothing says it deletes requests after processing; its data handling is otherwise vague. | [Engadget](https://www.engadget.com/mobile/smartphones/nothing-phone-3a-essential-spaces-ai-powered-app-done-right-163042976.html), [Nothing Community](https://nothing.community/de/d/56466-essential-space-now-supports-cloud-storage), [Android Authority](https://www.androidauthority.com/nothing-essential-space-cloud-storage-3661173/) |
| **OnePlus Plus Mind and Mind Space** (OnePlus 13s onward, OxygenOS 16) | The Plus Key captures a screenshot. It pulls out times, dates, places and events, makes a calendar entry in one tap, groups items into collections, and makes them searchable in AI Search. Gemini can read Mind Space. | **Not named.** Gemini is the connected assistant. | A mix: on-device plus the "Private Computing Cloud". OnePlus says cloud data is "not stored"; there is no technical detail. | [OnePlus AI page](https://www.oneplus.com/global/oneplus-ai), [Tech Advisor](https://www.techadvisor.com/article/2794311/oneplus-plus-mind-ai-hands-on.html), [Mighty Gadget](https://mightygadget.com/oneplus-ai-announced/) |
| **Apple Intelligence** (iOS 26, iOS 27 previewed at WWDC 8-9 Jun 2026) | Visual Intelligence on screenshots: Add to Calendar pre-fills the date, time and place and the user confirms, plus search, and "Ask" sends the screenshot to ChatGPT only if the user chooses. | An Apple Foundation Model of about 3B parameters with 2-bit weights and a 300M-parameter image encoder, covering 15 languages. Developers can call it through the Foundation Models framework, which supports typed output, tool calling and LoRA adapters. Apple says the next generation was developed with Gemini. | On-device first, then Private Cloud Compute. Which screenshot steps run where is **UNCONFIRMED**. | [Apple ML Research](https://machinelearning.apple.com/research/apple-foundation-models-2025-updates), [9to5Mac](https://9to5mac.com/2025/07/15/iphone-screenshots-are-getting-three-powerful-new-features-in-ios-26/), [TechCrunch WWDC25](https://techcrunch.com/2025/06/09/apple-brings-apple-intelligence-to-the-iphone-screen-at-wwdc-2025), [TechCrunch WWDC26](https://techcrunch.com/2026/06/09/wwdc-2026-everything-announced-on-siri-ai-os-27-apple-intelligence-and-more/) |

## 4. What this means for Nogging, in light of AGENTS.md

These are my inferences, not facts from the sources.

1. **The pattern everyone shares** is: the user captures something on purpose, the phone extracts title, summary, facts and dates, the app suggests an action, and the user confirms. That matches rule 4, as long as extraction happens only after Keep. Pixel processing every screenshot automatically is a step further than Nogging allows.
2. **The trust lesson.** Google moved Pixel Screenshots to the cloud with a changed setting label and no announcement, and it drew press backlash. If Nogging ever sends anything off the phone, including a future hosted tier, that should be its own consent op that defaults to off, in the style of `ConnectorAllowed`. It should not be a quiet change.
3. **Rule 3 split.** The model runs on the phone's own service: AICore through Kotlin, or Apple's framework through Swift. The Rust core would own the prompt and output schemas, the check of what comes back, and the ops that record it, so the app, the WASM extension and iOS all agree.
4. **Engineering constraints:**
   - AICore refuses background calls. Processing has to happen while Nogging is on screen, for example in the review sheet after Keep, or wait for the next time it is opened.
   - AICore is not on every phone and has quotas. Cheap phones in India (the CAT audience) mostly lack Nano, so a fallback is needed: ML Kit OCR plus core rules, or the reader's own AI key.
   - Chrome's Prompt API could serve the desktop extension but not the Android browser.