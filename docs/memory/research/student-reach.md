# What students use, and how Saekhi can reach each of it

Research, 2 Nov 2026, for the owner's request (memory node `feat-student-reach`).
The full sheet with field-by-field lists is the artifact
https://claude.ai/artifact/EXz7UR6BJnMN3Ag7k9KgT2; this note keeps the
findings that change what we build. Nothing here is built or decided.

## Access verdicts

| Source | Verdict | How, or what instead |
|---|---|---|
| Anything on screen, photos, scans, PDFs, a folder, voice, sleep (Health Connect), screen time, Study mode | Built | Share, selection menu, screen tile, power button, picker, scanner, linked folder, Health Connect, usage access, focus rules |
| Sleep without a watch | Doable now | Google's Sleep API (Activity Recognition, Android 10+): sleep and wake times from phone sensors, no stages |
| Calendar (any on the phone) | Doable now | READ_CALENDAR, busy/free only (ADR-0108's CalendarAllowed, not built) |
| Moodle, Canvas, Outlook deadlines | Doable now | The student's own iCal export link (Moodle: Export calendar -> Get URL; works without a login session) |
| WhatsApp groups | Doable now | WhatsApp's Export chat text file, shared in; dates and tasks found on the phone |
| Notion, Todoist, Obsidian | Doable now | Notion's MCP server (mcp.notion.com/mcp), Todoist's API, the vault folder |
| Anki | Doable now | AnkiDroid's API (permission com.ichi2.anki.permission.READ_WRITE_DATABASE) to add cards |
| Coding contests, exam dates | Doable now | Codeforces' public API; official notices published as content packs |
| Google Classroom, Tasks, YouTube | Needs review | Google sign-in and review; a college Workspace admin can block unapproved apps (always for under-18 accounts) |
| Every notification (SMS, placement, email alerts) | Needs review | Notification listener, plan step M30, its own ADR |
| Named places | Needs review | Geofences for places the reader names (dec-place-reminders); Play's background-location rules |
| Gmail, all of Drive | Heavy | Restricted scopes, yearly audit |
| Telegram channels | Heavy | TDLib and an api_id are allowed; Telegram watches accounts using other clients |
| SMS | Can't | Play limits to default SMS, phone or assistant apps; use the notification catch |
| Other apps' screens, unasked | Can't | Accessibility services are for accessibility tools; use the tile and power button |
| College ERP portals, Superset, Unstop, Internshala | Can't | No APIs; scraping refused (dec-tutor-apps); photos, PDFs, iCal, emails and notifications instead |
| Google Keep | Can't | Its API is for Workspace organisations; share or Takeout import |
| UPI and bank data | Can't | SMS closed, Account Aggregators are for regulated entities; the spending log (dec-spending-log) |
| Duolingo, Coursera, NPTEL progress; YouTube history | Can't | No personal APIs; minutes on screen plus one question (dec-tutor-apps) |

## New ideas the sheet proposes (none decided)

- One student shares the class timetable and exam dates to classmates by code.
- A "bring your semester" setup: timetable photo, Moodle link, one WhatsApp export.
- Attendance per subject with safe misses (rules vary by university; 75% is common, some allow condonation).
- SGPA/CGPA and the end-sem mark needed for a target.
- Doubts saved for a subject come up five minutes before its next class.
- Behaviour signals: planned vs actual time (planning fallacy), "Later" chains, pickups during a study block, ignored nudges, the app a capture came from. Each behind its own consent op, never a score or a streak.
- Interleaving in review sessions for maths and quant.
- Android 16 Live Updates for a running study block.

## Sources

- Moodle calendar export: https://docs.moodle.org/403/en/Calendar_export
- AnkiDroid API: https://github.com/ankidroid/Anki-Android/wiki/AnkiDroid-API
- Telegram API terms: https://core.telegram.org/api/terms
- Play SMS and Call Log policy: https://support.google.com/googleplay/android-developer/answer/10208820
- Workspace for Education third-party apps: https://workspaceupdates.googleblog.com/2024/11/request-access-to-third-party-apps-on-behalf-of-students.html
- Google Keep API (Workspace only): https://workspaceupdates.googleblog.com/2021/05/keep-audit-logs-and-api.html
- Sleep API: https://9to5google.com/?p=409740
- Attendance rules vary: https://bhattandjoshiassociates.com/ugc-guidelines-on-attendance-and-gujarat-universitys-policy/
- Superset (self-reported 600+ colleges): https://joinsuperset.com/university.html
- Planning fallacy: https://doi.org/10.1037/0022-3514.67.3.366 ; interleaving: https://doi.org/10.1007/s11251-007-9015-8
- No rigorous survey of Indian students' apps was found; the app lists come from student guides.
