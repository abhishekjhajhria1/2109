# MCP both ways: Saekhi calling other apps, and other AI apps reading Saekhi

Researched 15 Nov 2026, when the owner asked: *"can we connect with mcp of
other apps like with claude I can't connect with zomato and all other apps and
I can donthings can we do that here too and can the app in users phone have or
act like mcp or something that can share data with other ai apps"*.

## 1. Saekhi as a client of other apps' MCP servers

Technically nothing stops it: a remote MCP server is HTTPS plus OAuth 2.1,
and the phone (or Horizon) can speak both. What stops it is **who each server
lets in**. Food and shopping servers allow named AI clients, not any app.

| Server | Who may connect | What Saekhi would need |
|---|---|---|
| **Zomato** (`mcp-server.zomato.com/mcp`) | *"We are not allowing any third party apps to be built on top of Zomato MCP right now due to security and legal considerations."* Personal use by request form; OAuth redirect URIs allow-listed for Claude, ChatGPT, VS Code and Postman only | Closed. Zomato says to reach out for integration talks |
| **Swiggy** (Food, Instamart, Dineout) | A builders programme that names *"Agent platforms ... in-app agents ... that broker Swiggy on behalf of many end users"*. Production access by application (an *Individual developers* and an *Enterprises & startups* form), use-case review, gradual rollout; a new client's redirect scheme is allow-listed by email to builders@swiggy.in; an integration agreement, custom terms *"4+ weeks"* | An application by the owner. OAuth 2.1 with PKCE |
| **Notion** (`mcp.notion.com/mcp`) | Official remote server with OAuth (found 2 Nov, `q-mcp-client`) | Read-only first, as recommended on 2 Nov |

Ordering food or groceries is also a different kind of job from reading: a
search, a cart, an address and a payment, several steps a small rule set or a
270M model cannot drive. It needs an agent loop (Horizon, M57) and a
confirmation the reader taps before money moves. Until then
`dec-out-of-reach` holds: Saekhi says plainly it cannot order, and can hand
over to the reader's own app.

## 2. Saekhi as a server other AI apps read

- **Built, not live** (ADR-0089, ADR-0175): *What you studied*, *Your notes*
  and *Your day* are MCP connectors a reader pastes into Claude, ChatGPT or
  any MCP app. The host holds a sealed copy the phone publishes; the phone
  itself cannot be the server because Claude's and ChatGPT's connectors call
  an internet address, and a phone has none. Live once the owner runs
  `docs/runbooks/switch-on-the-servers.md` (`q-hosts-live`).
- **On the phone itself**: Android's answer is **AppFunctions** ("Android
  MCP"): an app exposes functions that on-device agents call. Android 16 and
  up, the Jetpack library still alpha; callers need `EXECUTE_APP_FUNCTIONS`,
  held by approved agents; Gemini's integration was a private preview for
  trusted testers as of May 2026. Planned as M32 (ADR-0135, not written).

## Sources (opened 15 Nov 2026)

- Zomato MCP README: https://github.com/Zomato/mcp-server-manifest
- Swiggy MCP, what it is: https://mcp.swiggy.com/builders/docs/start/what-is-swiggy-mcp/
- Swiggy MCP, connecting a client: https://mcp.swiggy.com/builders/docs/start/consumer/use-in-ai-client.md
- Swiggy MCP, production access: https://mcp.swiggy.com/builders/access/
- AppFunctions overview: https://developer.android.com/ai/appfunctions

---

# 22 Nov 2026: which apps' MCP servers Saekhi can reach, and who drives them

The owner asked, 22 Nov 2026: *"tell me about mvp servers of other apps how
we can connect with them and maybe on device ai or saekhi horizon can connect
with them and assist users"* (MCP servers). Read the 15 Nov sections above
first.

## 3. Servers that matter to a student or a working person

These were checked on the vendors' own pages where marked. The rest are from
directories and are **UNCONFIRMED**.

| App | Server | Can Saekhi connect for its readers? |
|---|---|---|
| **Google Calendar, Gmail, Drive, Docs, Sheets, People, Classroom** | `calendarmcp.googleapis.com/mcp/v1`, `gmailmcp.googleapis.com/mcp/v1`, `drivemcp.googleapis.com/mcp/v1`, and others. Streamable HTTP with OAuth (Google's guide, checked) | **Technically yes, in public developer preview** (since 1 May 2026, not GA). The OAuth client must be marked "for an AI-powered agent". The scopes are Google's usual ones: Gmail `gmail.readonly` / `compose` / `modify`. **The MCP pages say nothing about verification**, so Gmail's restricted scopes still mean Google's review and the yearly CASA audit (`q-gmail-route`). Calendar's `calendar.events.readonly` is a sensitive scope: a review, no audit. **Classroom is on the list, and that matters for college students.** |
| **Slack** | `mcp.slack.com/mcp` (Slack's docs, checked) | **Not yet.** "Only apps published in the Slack Marketplace and internal apps can use MCP." It needs a Slack app with a fixed ID, Marketplace review and a client secret, so it goes through Horizon, never the phone. |
| **Notion** | `mcp.notion.com/mcp`, OAuth | Open. The best first connector (decided 2 Nov, `q-mcp-client`). |
| **Swiggy** (Food, Instamart, Dineout) | `mcp.swiggy.com/food`, `/instamart`, `/dineout` | By application to Builders Club: individual or company form, security and use-case review, gradual rollout, 4+ weeks of terms. An in-app consumer agent is neither listed nor excluded; the page names builders@swiggy.in for that question. |
| **Zomato** | `mcp-server.zomato.com/mcp` | Closed to third-party apps (15 Nov). |
| Linear, GitHub, Atlassian, Asana, Figma | official remote servers with OAuth (directories) | For engineers. GitHub and Linear are open with OAuth. Figma and Vercel admit only clients in their catalogues. |
| Zepto, Uber, Ola, IRCTC, Razorpay | none official found | Hand off to their apps (`voice-and-acting.md` 3.2) |

## 4. How a client gets in: the auth rules changed in 2026

- The MCP spec of **28 July 2026** makes **Client ID Metadata Documents**
  the default way a client registers. The client's ID is an HTTPS URL that
  serves its metadata as JSON. Dynamic Client Registration is deprecated.
  Saekhi would publish one document at `saekhi.com`, and any server that
  supports the documents accepts it with no forms.
- In practice the big consumer servers still **allow-list clients**: Zomato,
  Slack (Marketplace only), Figma and Vercel (catalogues), Swiggy (by
  application). Whether a server is open or closed is a business decision,
  not a protocol one.

## 5. Who drives the tools: the phone's model, Horizon, or the core

| Driver | Good at | Not good at | Use it for |
|---|---|---|---|
| **The core's rules** | One reading, no model: "what's on my calendar", "my Notion tasks due this week" | Anything open-ended | Reading into the day: a connector's items become the same facts a shared screenshot gives (ADR-0151), placed in the day by the core |
| **Saekhi's small model on the phone** (ADR-0180, 270M) | Turning one sentence into one known action | Planning several tool calls, reading long results | Choosing *which* read to run from a sentence |
| **Gemini Nano** where the phone has it | Short summaries and rewording on the device | Multi-step tool use; only on some phones | Summarising what a read brought back, privately |
| **Saekhi Horizon** (cloud relay, ADR-0147/0149) | The agent loop: search, compare, draft, several calls in a row; it holds client secrets (Slack) | Privacy: whatever it reads leaves the phone | Ordering on Swiggy, Gmail triage, Slack. Each needs a tap before money moves or a message goes |

**Where the connection lives.** The phone can hold an OAuth token and call
an MCP server directly over HTTPS. That suits Notion, Google Calendar and
Classroom: the data comes straight to the phone and never passes through our
servers, the same promise as today. A server that needs a client secret or a
Marketplace app (Slack), or a long agent loop (ordering), runs through
Horizon, and the reader is told that the data passes through it.

## 6. Recommendation

1. **Read-only first, straight from the phone**: Notion, then Google
   Calendar and Classroom over Google's MCP servers. Each reading becomes
   facts the core places in the day, with no model needed. Calendar's
   busy hours are already read on the phone with no account
   (`SignalAllowed { calendar }`, ADR-0146), so Google's server adds event
   *titles* and Classroom's *assignments and due dates*.
2. **Apply to Swiggy's Builders Club now.** It is a form and 4+ weeks, so
   start the clock. Ordering waits for Horizon's loop (M57) and a tap before
   paying.
3. **Publish a Client ID Metadata Document** at `saekhi.com`, so every
   server that follows the 2026 spec takes Saekhi with no forms.
4. **Gmail and Slack wait**: Gmail for the CASA decision (`q-gmail-route`),
   Slack for a Marketplace listing.
5. Each connector is its own consent op (`ConnectorAllowed`, rule 4),
   withdrawable, and tells the reader whether data passes through Horizon.

## Sources (opened 22 Nov 2026)

- Google Workspace MCP servers: https://developers.google.com/workspace/guides/configure-mcp-servers
- Workspace developer preview, May 2026: https://workspaceupdates.googleblog.com/2026/05/agent-tools-and-security-updates-for-workspace-developers.html
- Slack MCP server: https://docs.slack.dev/ai/slack-mcp-server
- Swiggy Builders Club access: https://mcp.swiggy.com/builders/access/
- MCP client registration (2026-07-28 spec): https://modelcontextprotocol.io/specification/2026-07-28/basic/authorization/client-registration
- CIMD vs DCR: https://auth0.com/blog/cimd-vs-dcr-mcp-registration/
- Swiggy and Zomato MCP overview: https://trucommerce.ai/insights/zomato-mcp-swiggy-mcp-servers
- Remote MCP directory: https://www.openhelm.ai/blog/best-remote-mcp-servers-2026

## 7. How to set it up, step by step (22-28 Nov 2026)

The owner asked, 28 Nov 2026, how to set up MCP and connectors *"cost
effectively and smartly"*. This is the build order. Each step costs nothing
to run unless it says so.

| Step | What | Where it runs | Cost |
|---|---|---|---|
| 1 | **Saekhi's own client identity.** Publish `https://saekhi.com/oauth/client.json` (a Client ID Metadata Document: name, logo, redirect URI `https://saekhi.com/oauth/back`, made an Android App Link to `com.saekhi.app`). It is a static file on the site that already exists | Cloudflare (the site) | ₹0 |
| 2 | **A small MCP client in the app.** MCP over HTTPS is JSON-RPC posted to one URL: `initialize`, `tools/list`, `tools/call`. It is Dart, because the core does no network (rule 3 keeps *what to do with the answer* in the core). OAuth 2.1 with PKCE opens in a Custom Tab and comes back through the App Link. The token is kept in Android Keystore and never in the log | The phone | ₹0 |
| 3 | **An allow-list per connector**, written in the core: which tools may be called (read-only first), and how each result becomes facts for the day. A Notion task with a date becomes the same kind of item a shared screenshot makes (ADR-0151). Nothing is written to the log until the reader keeps it (rule 4) | The core | ₹0 |
| 4 | **Consent**: `ConnectorAllowed { connector }` (the op exists), shown in Settings > What Saekhi may use with Disconnect | The core and the app | ₹0 |
| 5 | **Notion first** (open, OAuth, no review), then **Google Calendar and Classroom** through Google's MCP servers. Google needs its OAuth verification for sensitive scopes: free, but it takes weeks and needs the privacy policy live, so start it the day the site is live | The phone, with Google's review | ₹0, time |
| 6 | **Through Horizon only when it must**: Slack (a client secret and a Marketplace app), Swiggy (after Builders Club approval), and any job of several steps. Horizon holds the secret; the reader is told the data passes through it; a tap before money moves or a message goes | Cloudflare Worker (built, ADR-0147) | Free tier, then capped (ADR-0187) |
| 7 | **Saekhi as a server for other AI apps** is already built: ADR-0089 and ADR-0175 (*What you studied*, *Your notes*, *Your day*). It is live once the owner adds the Cloudflare token and runs *Deploy the servers* (`docs/runbooks/switch-on-the-servers.md`) | Cloudflare Workers | Free tier |

**What makes this the smart route.** No server of ours sits between the
reader and Notion or Google, so there is no bill per user and no extra
privacy story. The core's rules turn results into the day, so no model call
is needed for reading. The 2026 client document means new servers accept
Saekhi without a form per app. Horizon is used only where a secret or a
multi-step job makes it unavoidable.
