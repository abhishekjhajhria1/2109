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
