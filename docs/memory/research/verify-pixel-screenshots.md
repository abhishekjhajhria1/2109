# Adversarial check: "pixel-screenshots" report

I checked the report's claims against official sources fetched on 20 Oct 2026. Most of its core facts hold. Five claims are wrong or unsupported. The biggest problems are what it leaves out: the ML Kit GenAI terms (18+ only), Play's limits on model size, the Gemma 3n licence, the current Apple developer offer, and the Prompt API's input limits.

## A. Claims that are WRONG or UNSUPPORTED

| # | Report claim | Correct fact | Source |
|---|---|---|---|
| A1 | Pixel Screenshots model "downloads on first use" | The help page says the download is Wi-Fi only, that a "Download Paused" card appears, and that "some AI features will be disabled until the download is complete". It never says "on first use". That wording is UNSUPPORTED. | [Pixel Phone Help](https://support.google.com/pixelphone/answer/15312581) |
| A2 | The AI setting is needed for "natural-language search with action chips" and "notes and reminders" | The page lists four things the AI setting turns on: "Generate titles and summaries", "Get suggested actions", "Search for your screenshots" and "Get suggestions to add to your collections". "Notes and reminders" and "action chips" are not on the page. UNSUPPORTED. | [Pixel Phone Help](https://support.google.com/pixelphone/answer/15312581) |
| A3 | "No Google announcement could be found" for the cloud change | There was no press release, but Google did give a reason inside the app: new strings say the change will "help you get even more from your screenshots". "Quiet" is fair. "No statement" is not. | [9to5Google, 17 Jun 2026](https://9to5google.com/2026/06/17/pixel-screenshots-cloud-ai/), [Droid Life](https://www.droid-life.com/?p=321834) |
| A4 | Gemma 3n quantised file is "about 3 GB" | The official LiteRT-LM repo lists `gemma-3n-E2B-it-int4.litertlm` at **3.66 GB** (Android), 3.04 GB (Web build) and 4.33 GB (MediaTek build). The "2-3 GB RAM" figure is also unsupported: DeepMind's "2B/4B" are *effective-parameter memory footprints*, not GB of RAM. | [HF files](https://huggingface.co/google/gemma-3n-E2B-it-litert-lm/tree/main), [DeepMind Gemma 3n](https://deepmind.google/models/gemma/gemma-3n/) |
| A5 | Samsung Now Nudge works "inside messaging apps, WhatsApp included" | The sources disagree. Samsung's own press release names Samsung Messages and "some third-party apps such as Google Messages and Google Chat". It does not mention WhatsApp, and it requires a Samsung Account. WhatsApp support comes only from Android Authority, so it is UNCONFIRMED. | [Samsung newsroom](https://samsungmobilepress.com/articles/samsung-unveils-galaxy-s26-series-intuitive-galaxy-ai), [Android Authority (search result)](https://www.androidauthority.com/galaxy-s26-now-nudge-3643684/) |

## B. Claims that are right but need a caveat

**Pixel Screenshots and AICore**
- **AICore and Private Compute Services fetch the model for Screenshots.** The mechanism (AICore has no internet access; downloads go through Private Compute Services) is confirmed for AICore in general. For Screenshots, Google only lists both as apps that must be up to date; it does not say the Screenshots model goes through AICore. [Android Developers](https://developer.android.com/ai/gemini-nano), [Pixel Phone Help](https://support.google.com/pixelphone/answer/15312581)
- **Phone, language and country lists:** all confirmed word for word.
- **AICore storage:** the report marks the whole row UNCONFIRMED, which is too cautious. Google's AICore support page (per press coverage) confirms that the old and new models are kept side by side for up to 3 days. Only the GB figures (about 7 GB, 11-12 GB during an update) are unconfirmed. [9to5Google](https://9to5google.com/2026/05/02/android-aicore-storage/), [Android Authority](https://www.androidauthority.com/google-aicore-storage-reason-3663061/)
- **"15 screenshots a day":** this is 2024 launch data. The original Android Authority page returned 403 to me. The idle-and-charging condition is in Google's help page today; the 15/day number is not. [Pixel Phone Help](https://support.google.com/pixelphone/answer/15312581)
- **Private AI Compute:**
  - Confirmed by Google's blog (11 Nov 2025): TPUs, "Titanium Intelligence Enclaves", remote attestation, "not even Google", and Magic Cue (Pixel 10) and Recorder as the first users.
  - The Network Usage log detail comes only from 9to5Google. You must turn on Developer options first, then go to Android System Intelligence > Network Usage log.
  - [Google blog](https://blog.google/technology/ai/google-private-ai-compute/), [9to5Google](https://9to5google.com/2025/11/11/google-private-ai-compute-pixel/)

**ML Kit GenAI**
- **Device list:** confirmed, but there are two separate lists.
  - The Summarization / Proofreading / Rewriting / Image-description list is wider than the Prompt API list. For example, the Galaxy S25 supports those four APIs but is not on the Prompt API list.
  - The list includes several phones sold in India, such as OnePlus 13/13s/15/15R, iQOO 13/15, POCO X7 Pro / X8 Pro / F7 Ultra and realme GT 7 Pro. Most are flagships, but the POCO X-series are mid-range.
  - So "cheap phones in India mostly lack Nano" holds for budget phones, not for the whole mid-range.
  - [ML Kit GenAI](https://developers.google.com/ml-kit/genai)
- **Foreground-only, `BUSY` and `PER_APP_BATTERY_USE_QUOTA_EXCEEDED`:** confirmed word for word. [ML Kit GenAI](https://developers.google.com/ml-kit/genai)
- **"Beta":** the Prompt API page says it "is not subject to any SLA or deprecation policy" and may "break backward compatibility". [Prompt API](https://developers.google.com/ml-kit/genai/prompt/android)
- **Prefix caching is "Experimental".** The GenAI terms forbid using anything marked "Experimental Access" in production. [GenAI terms](https://developers.google.com/ml-kit/genai-terms)
- **Firebase AI Logic Hybrid fallback:** confirmed on [developer.android.com/ai/hybrid](https://developer.android.com/ai/hybrid). Caveats:
  - The April 2026 announcement calls it **experimental**.
  - Its on-device side handles only single-turn text, or text plus one bitmap image.
  - It is a new Firebase dependency that sends data to Google's cloud. Under rule 4 that needs its own consent op, defaulting to off.
  - [Android Developers blog, Apr 2026](https://android-developers.googleblog.com/2026/04/Hybrid-inference-and-new-AI-models-are-coming-to-Android.html)

**Gemma**
- **Gemma 4 E2B/E4B:** Apache 2.0, 31 Mar 2026, and text, image and audio input are all confirmed. The E2B is "2.3B effective (5.1B with embeddings)" with a 128K context. [HF Gemma 4 E2B](https://huggingface.co/google/gemma-4-E2B-it), [Gemma releases](https://ai.google.dev/gemma/docs/releases)
- **Gemma release log:** that page now says it is deprecated and points to gemma.ai.
- **Real Gemma 4 E2B numbers (official LiteRT-LM card):**
  - File: 2583 MB.
  - Samsung S26 Ultra, CPU backend: 46.9 tokens/s decode, 1733 MB peak memory.
  - Same phone, GPU backend: 52.1 tokens/s decode, 676 MB peak memory.
  - The same card says "Gemma 4 is available through Android AI Core as Gemini Nano, which is the recommended path for production applications".
  - [litert-community card](https://huggingface.co/litert-community/gemma-4-E2B-it-litert-lm)

**Apple**
- **The ~3B, 2-bit, 300M-encoder, 15-language model** is confirmed, but it is the 2025 (iOS 26) model. [Apple ML Research](https://machinelearning.apple.com/research/apple-foundation-models-2025-updates)
- **iOS 27:** Apple "collaborated with Google and the Gemini family of models to develop the next generation". Apple has not published the size of the new on-device model, so it is UNCONFIRMED. [TechCrunch WWDC26](https://techcrunch.com/2026/06/09/wwdc-2026-everything-announced-on-siri-ai-os-27-apple-intelligence-and-more/)
- **"Adapters"** need a caveat: they are rank-32, trained with Apple's Python toolkit, and must be retrained for every new base model.

**Other vendors**
- **Nothing Essential Space "runs in the cloud":** that is only half right.
  - A blog quoting Nothing says captures are stored on the device, and anything sent to the cloud is encrypted and deleted after the task. The blog's domain, nothingtec.com, may not be Nothing's own, so this is UNCONFIRMED.
  - Users have reported a "monthly processing limit reached" warning.
  - [nothingtec.com](https://nothingtec.com/en/?p=2107), [The Outpost](https://theoutpost.ai/news-story/nothing-s-essential-space-ai-feature-hits-processing-limits-sparking-subscription-concerns-14100/)
- **OnePlus:** coverage says data is processed in the cloud but stored only on the device. Plus Mind launched on the OnePlus 13s in mid-2025, before OxygenOS 16. [Mighty Gadget](https://mightygadget.com/oneplus-ai-announced/), [MobileSyrup](https://mobilesyrup.com/2025/10/16/oneplus-oxygenos-16-plus-mind/)

**Chrome Prompt API**
- All requirements are confirmed. Also note that Chrome for Android doesn't support extensions at all, so "not Android" adds no extra limit for the browser extension. [Chrome Prompt API](https://developer.chrome.com/docs/ai/prompt-api)

## C. Important omissions

1. **The ML Kit GenAI terms are 18+ only.**
   - "You must be 18 years of age or older to use the APIs." You may not use them in an app "directed towards or is likely to be accessed by individuals under the age of 18."
   - This matters for an exam-prep app whose audience may include school-age CAT/JEE-adjacent students, and it needs an owner decision.
   - The terms also forbid using the APIs to build products that compete with them, forbid medical use, and limit use to "the features described" in the docs.
   - [ML Kit GenAI terms](https://developers.google.com/ml-kit/genai-terms)
2. **Play delivery of our own model (Play for On-device AI, beta):**
   - Each AI pack can be at most **1.5 GB compressed**, and the app can be at most 4 GB in total.
   - Delivery can be at install time, fast-follow or on demand.
   - Packs can be targeted by chip, device model or RAM.
   - Models "shouldn't be offered to other apps".
   - The delivery library is `0.1.1-alpha01`.
   - Gemma 3n E2B (3.66 GB) and Gemma 4 E2B (2.58 GB) are larger than one pack before compression. Whether they fit after compression is UNCONFIRMED.
   - [Play for On-device AI](https://developer.android.com/google/play/on-device-ai)
3. **Gemma 3n's licence is the Gemma licence, not Apache.** Its card says "License: gemma", and access is gated behind accepting it. Only Gemma 4 is Apache 2.0. [HF Gemma 3n card](https://huggingface.co/google/gemma-3n-E2B-it-litert-lm)
4. **Prompt API limits:**
   - Input must be under **4000 tokens**.
   - Android API 26 or higher.
   - **Not supported on phones with an unlocked bootloader.**
   - May fail just after device setup or an AICore reset.
   - The app can trigger the Nano download itself (`checkStatus()` returns `DOWNLOADABLE`, then `download()`). This is the "downloads a model on device" behaviour the owner saw.
   - [Prompt API get started](https://developers.google.com/ml-kit/genai/prompt/android/get-started)
5. **Text from images:** Google itself recommends running ML Kit Text Recognition before the Prompt API for images with text. That fits Nogging's existing OCR-then-core path. [Prompt API](https://developers.google.com/ml-kit/genai/prompt/android)
6. **Speech recognition, basic mode:** it runs on the traditional on-device model on most Android phones with API 31 or higher, not just Nano phones. This is a cheap path for voice notes on budget phones. [ML Kit GenAI](https://developers.google.com/ml-kit/genai)
7. **Apple in iOS 27 (missing from the report):**
   - The Foundation Models framework now accepts any provider that conforms to its Language Model protocol, naming "Claude and Gemini". That maps directly onto the reader's own AI key.
   - It adds multimodal prompts, with Vision's OCR and barcode tools callable by the model on-device, and Dynamic Profiles.
   - Apps in the **Small Business Program with fewer than 2M first-time downloads get the next-gen Apple Foundation Model on Private Cloud Compute at no cloud API cost**. That is a free hosted tier for iOS.
   - [Apple WWDC26 iOS guide](https://developer.apple.com/wwdc26/guides/ios/)
8. **Play's AI-Generated Content policy:** a whole-life assistant where "text-to-text AI chatbot interaction is a central feature" is in scope. Apps that only use AI to improve an existing feature are out of scope "at this time". The current page refers to the User Generated Content policy; the in-app reporting requirement is in 2023 press coverage only, so it is UNCONFIRMED against the live page. [Play AI-Generated Content policy](https://support.google.com/googleplay/android-developer/answer/14094294), [9to5Google 2023](https://9to5google.com/2023/10/25/google-play-gen-ai-policy/)
9. **Pixel 11 launch post:** it does not say "nano-v4". It says "runs the latest Gemini Nano model" and gives AI tasks "up to 3.5 times faster" than Tensor G5. Linking nano-v4 to Gemma 4 is UNCONFIRMED. [Google blog](https://blog.google/products-and-platforms/devices/pixel/google-pixel-11-pro-xl/)
10. **Rule 3 split:** the report's point that AICore can only be called from the Kotlin platform side, and never from the WASM extension, is correct. It should also say that the 4000-token input cap and the foreground-only rule decide how the core's prompts must be split into pieces.