// saekhi.com's home page behaviour (see src/cinema/cinema.css for what the page is).
// The libraries come from npm and are bundled; the page logic is the prototype's.
import gsap from "gsap";
import { ScrollTrigger } from "gsap/ScrollTrigger";
import Lenis from "lenis";
import "@fontsource-variable/inter-tight";
import "../cinema/cinema.css";
import { initDaylight } from "../cinema/daylight.js";
import { EVERYTHING, EVERYTHING_COUNT, BUILDING, COMING, FAQ } from "../content/home";

window.gsap = gsap;
window.ScrollTrigger = ScrollTrigger;
window.Lenis = Lenis;
(function () {
  var still = matchMedia("(prefers-reduced-motion: reduce)").matches;
  var small = matchMedia("(max-width: 900px)").matches;
  var root = document.documentElement;
  root.setAttribute("data-who", "general");

  function fillTrack(id, words, mode) {
    var el = document.getElementById(id), h = "";
    if (!el) return;
    for (var k = 0; k < 2; k++) words.forEach(function (w, i) {
      h += mode === "slip" ? (i % 2 ? "<span><s>" + w + "</s></span>" : "<span><b>·</b> " + w + "</span>") : "<span>" + w + "</span>";
    });
    el.innerHTML = h;
  }

  /* ---------- Four weeks. Every Saekhi action in each is in the beta. ---------- */
  /* The day's things on the blocks, one column a day (0 = Mon ... 4 = Fri). */
  var TAGS = {
    general: [["Stand-up 9:30", 0], ["Call Riya", 0], ["Reply to Arjun", 1], ["Review moved", 1], ["Invoice 4471", 2], ["Vendor review?", 2], ["Gym 7 am", 3], ["Numbers by EOD", 3], ["Dentist", 4], ["Form due Fri", 4], ["Deck at 6", 4], ["Read: Raft", 2]],
    student: [["Lab record", 0], ["Assignment 3", 0], ["Club meeting", 1], ["Call home", 1], ["Attendance 74%", 1], ["Placement drive", 2], ["Hostel fee", 2], ["Mid-sem", 3], ["Project review", 3], ["Viva", 4], ["Internship form", 4], ["Mess bill", 4]],
    engineer: [["Stand-up", 0], ["PR review", 0], ["Release plan", 1], ["On-call", 1], ["Reply to Dev", 1], ["Migration?", 2], ["1:1", 2], ["Design doc", 3], ["Incident review", 3], ["Read: Raft", 3], ["Ticket 2231", 4], ["Deploy", 4]],
    manager: [["Morning brief", 0], ["Hiring sync", 0], ["Budget review", 1], ["1:1 with Arjun", 1], ["Approve leave", 1], ["Vendor call", 2], ["Team offsite?", 2], ["Reply to Finance", 2], ["Follow-ups", 3], ["Board notes", 3], ["QBR deck", 4], ["Roadmap review", 4]]
  };
  var FRI = { small: "Evening", what: "Seven things left. The evening holds three.", stamp: "What can wait, waits", did: "Nothing due today was moved. The rest got a free time next week." };
  var PERSONAS = {
    general: {
      chip: "Anyone", kicker: "A personal assistant on your phone", next: "Send the deck",
      labels: ["Deck @ 6", "Call Riya", "Form · Fri 5pm", "Review moved", "Invoice 4471", "Stand-up 9:30", "Read: Raft", "Numbers by EOD", "Dentist", "Dinner Sun", "Vendor review?", "Reply to Arjun"],
      slips: ["Follow-up never sent", "Deadline in a screenshot", "Three people waiting", "Said yes too fast", "Read it, lost it", "Where did I write that", "The week vanished", "Reply owed since Monday"],
      days: null,
      afterWeek: "Recognised your week in there? Saekhi is free in the beta.",
      corpLabel: "Classes, meetings or both", corpTitle: "Whatever fills your day.<br><span>Built for that.</span>",
      corpLead: "Your classes or your calendar run the day. Saekhi plans what's left around them, speaks for you while you're in class or a meeting, and weighs every new ask before you take it on.",
      mtgs: [[9.5, 10, "Stand-up", "15 min · team"], [10.5, 11.5, "Design review", "Room 4"], [12, 12.5, "1:1 with Arjun", ""], [14, 15.5, "Quarterly review", "You're presenting", 1], [16, 16.5, "Vendor call", ""], [17, 17.5, "Hiring sync", ""]],
      pingsTitle: "While you're in the 2 pm",
      pings: [["WhatsApp · Riya", "Call me when you're out?"], ["Messages · Dev", "Need your numbers before EOD"], ["Telegram · Finance", "Invoice 4471 to approve"], ["WhatsApp · Mum", "Dinner Sunday?"]],
      reply: "In a meeting till 3:30, will call you after.", ask: "What if I start the vendor review, weekdays 2 hours a day?", bar3: "Time to learn",
      roles: ["System design", "The Ledger", "Product management", "Go to market", "Speaking to a room", "Diagnosing a live system", "Every Pattern", "LLM engineering", "Writing well", "Money at Scale", "DevOps and SRE", "Statistics"],
      rolesLine: "65 roadmaps for engineers and managers. What you learn comes back just before you'd forget it.",
      solveLabel: "The problems, and what Saekhi does", solveTitle: "What it takes off your plate.",
      solve: [
        ["Things arrive in a dozen apps", "It catches.", "Share from any app, keep a screenshot, say it out loud. Dates, links and numbers are pulled out for you.", ["A notice photo in the class group", "A release plan screenshot", "A budget date in an email"]],
        ["A list isn't a day", "It plans.", "Today around your classes or your calendar's busy hours, with one thing to do next and the reason why.", ["Study around lectures and labs", "PR reviews between meetings", "The deck before the QBR"]],
        ["The day goes sideways", "It keeps up.", "Reminders ring when you said. While you're busy, the people you pick hear when you're free. What can wait, waits.", ["Five messages during lab", "Pinged mid-incident", "Three people waiting on a reply"]],
        ["No time to get better", "It grows you.", "Roadmaps for your field, and what you learn comes back just before you'd forget it.", ["SDE-1 and CAT Quant", "System design and Rust", "Product management and the Ledger"]]]
    },
    student: {
      chip: "College", kicker: "A college student's week", next: "Finish the lab record",
      labels: ["Lab record · Mon", "Mid-sem · Thu", "Placement drive", "Hostel fee by 25th", "Viva Friday", "Assignment 3", "Attendance 74%", "Internship form", "Club meeting", "Project review", "Mess bill", "Call home"],
      slips: ["Notice was a photo in the class group", "Mid-sem date changed", "Five messages in lab", "Said yes to the fest team", "Lab record due tonight", "Attendance below 75%", "Internship form missed", "The semester vanished"],
      days: [
        { small: "Class group · 8:40", what: "Mid-sem moved to Thursday. The notice is a photo.", stamp: "Date found, reminder set", did: "Shared to Saekhi in one tap. The new date and the room came out of the picture." },
        { small: "During the 2 pm lab", what: "Five people write. You can't answer.", stamp: "Told you're busy", did: "The people you picked heard “in lab till 4”, once. Afterwards: who wrote, about what." },
        { small: "Club secretary · 14:05", what: "“Join the tech fest core team? 6 hours a week.”", stamp: "Weighed against your week", did: "“What if I join the tech fest core team, 6 hours a week?” Your week, planned twice. You saw what it costs your study time first." },
        { small: "You said · 16:30", what: "“I'll finish the lab record tonight.”", stamp: "Rings tonight", did: "It became a task for tonight. Done or Later, right from the notification." },
        FRI],
      afterWeek: "That's a normal week in college. Saekhi is free in the beta.",
      corpLabel: "For college students", corpTitle: "Classes, labs, placements?<br><span>Built for that.</span>",
      corpLead: "Your timetable runs the day. Saekhi plans what's left around it, speaks for you while you're in class, and weighs every new thing before you take it on.",
      mtgs: [[9, 10, "Data structures", "Lecture · LT-2"], [10, 11, "Operating systems", "Lecture · LT-4"], [11.5, 12.5, "Library", "Assignment 3"], [14, 16, "Physics lab", "Lab B · attendance taken", 1], [16.5, 17, "Placement talk", "Seminar hall"], [17.5, 18, "Club meeting", ""]],
      pingsTitle: "While you're in the 2 pm lab",
      pings: [["WhatsApp · Class group", "Mid-sem moved to Thursday"], ["WhatsApp · Riya", "Notes from today's lecture?"], ["Telegram · Placement cell", "Internship form closes Fri 5 pm"], ["WhatsApp · Mum", "Call when free?"]],
      reply: "In lab till 4, will call you after.", ask: "What if I join the tech fest core team, 6 hours a week?", bar3: "Study time",
      roles: ["SDE-1: software engineer", "Theory of DSA", "Every Pattern", "Interviewing", "Data analyst", "CAT Quant", "GRE Quant", "Engineering maths", "Python", "System design", "Speaking to a room", "Personal finance"],
      rolesLine: "Roadmaps for placements, CAT and GRE, and your engineering subjects. What you learn comes back just before you'd forget it.",
      solveLabel: "A college student's problems, and what Saekhi does", solveTitle: "What it takes off a college student's plate.",
      solve: [
        ["Notices arrive as photos in the class group", "Your semester, from a photo.", "A photo of the timetable or a notice becomes your classes, rooms and dates, each one tap from a reminder."],
        ["Attendance slips toward 75%", "Attendance, kept for you.", "After each class, I was there or Missed it in one tap. Ask “Can I miss Physics?” and Saekhi tells you what your attendance can take."],
        ["Mid-sems, assignments and placements in one month", "Study time that fits.", "Study blocks placed around classes and labs, and Study mode keeps the phone quiet until the block ends."],
        ["You learn it for the exam, and it's gone by placements", "It stays learned.", "What you learn comes back just before you'd forget it, on roadmaps for SDE-1, DSA patterns, CAT and more."]]
    },
    engineer: {
      chip: "Engineer", kicker: "An engineer's week", next: "Review Dev's PR",
      labels: ["PR review", "Deploy @ 4", "On-call Sat", "Stand-up 9:30", "Fix flaky test", "Sprint demo", "Read: Raft", "1:1 with lead", "Incident notes", "RFC comments", "Dentist", "Reply to PM"],
      slips: ["Release notes in a screenshot", "Pinged mid-incident", "Said yes to another ticket", "PR review promised", "Read it, lost it", "Where was that RFC", "On-call creeping in", "The sprint vanished"],
      days: [
        { small: "Team group · 8:40", what: "Release moved. The plan is in a screenshot.", stamp: "Date found, reminder set", did: "Shared to Saekhi in one tap. The new time and the call link came out of the picture." },
        { small: "During the 2 pm incident review", what: "Three people write. You can't answer.", stamp: "Told you're busy", did: "The people you picked heard “in a review till 3:30”, once. Afterwards: who wrote, about what." },
        { small: "Your lead · 14:05", what: "“Could you also pick up the migration?”", stamp: "Weighed against your week", did: "“What if I take the migration, weekdays 2 hours a day?” Your week, planned twice. You saw the cost before saying yes." },
        { small: "You said · 16:30", what: "“I'll review Dev's PR at six.”", stamp: "Rings at six", did: "It became a task with a time. Done or Later, right from the notification." },
        FRI],
      afterWeek: "That's most sprints. Saekhi is free in the beta.",
      corpLabel: "For engineers", corpTitle: "Meetings and PRs?<br><span>Built for that.</span>",
      corpLead: "Your calendar runs the day. Saekhi plans what's left around it, speaks for you while you're in a review, and weighs every new ask before you take it on.",
      mtgs: [[9.5, 9.75, "Stand-up", "15 min · team"], [10, 11.5, "PR reviews", "Blocked on your calendar"], [12, 12.5, "1:1 with your lead", ""], [14, 15.5, "Incident review", "You're presenting", 1], [16, 16.5, "Deploy", "Release 4.2"], [17, 17.5, "Sprint planning", ""]],
      pingsTitle: "While you're in the 2 pm review",
      pings: [["WhatsApp · Riya", "Call me when you're out?"], ["Messages · Dev", "Can you look at my PR?"], ["Telegram · Ops", "On-call swap for Saturday?"], ["WhatsApp · Mum", "Dinner Sunday?"]],
      reply: "In a review till 3:30, will call you after.", ask: "What if I take the migration, weekdays 2 hours a day?", bar3: "Time to learn",
      roles: ["System design", "The Blueprint", "Diagnosing a live system", "Rust", "LLM engineering", "Every Pattern", "Low-level design", "DevOps and SRE", "Sharp edges", "Go", "Networking", "Security"],
      rolesLine: "From the fallacies of distributed computing to Rust. What you learn comes back just before you'd forget it.",
      solveLabel: "An engineer's problems, and what Saekhi does", solveTitle: "What it takes off an engineer's plate.",
      solve: [
        ["Context switching, all day", "One place for what lands.", "Share anything from any app. Dates, links and numbers come out of screenshots and PDFs, one tap from a reminder."],
        ["Pinged while you're in a review", "It speaks for you.", "The people you pick hear when you're free, once. Afterwards: who wrote, and about what."],
        ["Another ticket, another yes", "See the cost first.", "“What if I take the migration?” Your week planned twice, before you agree."],
        ["A new stack every quarter", "Keep up without cramming.", "Roadmaps from system design to Rust, recall before you forget, and a browser extension to save what you read at your desk."]]
    },
    manager: {
      chip: "Manager", kicker: "A manager's week", next: "Send the QBR deck",
      labels: ["1:1 Arjun", "Hiring loop", "Budget by Fri", "QBR deck", "Approve leave", "Vendor call", "Offsite plan", "Priya's doc", "Board update", "Read: pricing", "Dentist", "Reply to CFO"],
      slips: ["Owed three replies", "Said yes to another project", "The deck at six", "Budget in a screenshot", "Leave left unapproved", "Read it, lost it", "Where were those notes", "The week vanished"],
      days: [
        { small: "Leadership group · 8:40", what: "Budget review moved. The date is in a screenshot.", stamp: "Date found, reminder set", did: "Shared to Saekhi in one tap. The new date and the call link came out of the picture." },
        { small: "During the 2 pm QBR", what: "Three people write. You can't answer.", stamp: "Told you're busy", did: "The people you picked heard “in the QBR till 3:30”, once. Afterwards: who wrote, about what." },
        { small: "Your VP · 14:05", what: "“Could your team also own the vendor rollout?”", stamp: "Weighed against your week", did: "“What if I take the vendor rollout, weekdays 2 hours a day?” Your week, planned twice. You saw the cost before saying yes." },
        { small: "You said · 16:30", what: "“I'll send the QBR deck at six.”", stamp: "Rings at six", did: "It became a task with a time. Done or Later, right from the notification." },
        FRI],
      afterWeek: "That's an ordinary quarter-end. Saekhi is free in the beta.",
      corpLabel: "For managers and team leads", corpTitle: "Back-to-back?<br><span>Built for that.</span>",
      corpLead: "Your calendar runs the day. Saekhi plans what's left around it, speaks for you while you're in a room, and weighs every new ask before you take it on.",
      mtgs: [[9.5, 10, "Leadership sync", ""], [10.5, 11, "1:1 with Arjun", ""], [11, 11.5, "1:1 with Priya", ""], [14, 15.5, "QBR", "You're presenting", 1], [16, 16.5, "Hiring debrief", ""], [17, 17.5, "Vendor call", ""]],
      pingsTitle: "While you're in the 2 pm QBR",
      pings: [["WhatsApp · Riya", "Call me when you're out?"], ["Messages · Arjun", "Can we move our 1:1?"], ["Telegram · Finance", "Budget sheet ready to approve"], ["WhatsApp · Mum", "Dinner Sunday?"]],
      reply: "In the QBR till 3:30, will call you after.", ask: "What if I take the vendor rollout, weekdays 2 hours a day?", bar3: "Time to learn",
      roles: ["Product management", "Go to market", "The Ledger", "Money at Scale", "Speaking to a room", "Writing well", "Economics", "Product manager", "Data analysis", "Statistics", "Personal finance", "UX and interface design"],
      rolesLine: "From go-to-market to the balance sheet. What you learn comes back just before you'd forget it.",
      solveLabel: "A manager's problems, and what Saekhi does", solveTitle: "What it takes off a manager's plate.",
      solve: [
        ["Back-to-back from nine to six", "The day, in one look.", "A morning brief at the time you choose: what's due, what's waiting on you, and the one thing to do first."],
        ["Everyone needs an answer now", "Replies, handled.", "Busy replies while you're in a room, and a draft or an event from one line: “schedule coffee with Max at 4”."],
        ["More asks than hours", "Say yes on purpose.", "What if weighs every new commitment. What can wait says what can move, and never touches what's due today."],
        ["“Where did I note that?”", "Your notes, answered.", "Ask what you kept and see where each answer came from. A Sunday look back shows where the week went."]]
    }
  };

  /* What else changes with the role: the headline, the load, the close,
     the roadmap count (from the app's catalogue) and how the storm moves. */
  var EXTRA = {
    general: { head: ["Your week is", "too much", "to carry."], pain: "Messages, deadlines and promises, from a dozen apps.", load: "A head holds about four things at once. A week hands you hundreds. It isn't you. It's the load, and Saekhi carries it so your head can do the work.",
      close: ["Less on your mind.", "More in it."], roads: [83, "roadmaps, from exams to the balance sheet"] },
    student: { head: ["Your semester is", "too much", "to carry."], pain: "Notices in photos, attendance at 74%, mid-sems and placements in the same month.", load: "A head holds about four things at once. A semester hands you hundreds: classes, labs, mid-sems, placements. It isn't you. It's the load, and Saekhi carries it so you can learn.",
      close: ["Less chasing.", "More learning."], roads: [65, "roadmaps for placements, exams and your subjects"] },
    engineer: { head: ["Your sprint is", "too much", "to carry."], pain: "Tickets, reviews, pings and a release, all before lunch.", load: "A head holds about four things at once. A sprint hands you hundreds: tickets, reviews, pings, releases. It isn't you. It's the load, and Saekhi carries it so you can build.",
      close: ["Less switching.", "More building."], roads: [60, "roadmaps for engineers"] },
    manager: { head: ["Your calendar is", "too much", "to carry."], pain: "Nine meetings, three people waiting, and a deck due at six.", load: "A head holds about four things at once. A quarter hands you hundreds: meetings, approvals, people waiting on you. It isn't you. It's the load, and Saekhi carries it so you can lead.",
      close: ["Fewer loose ends.", "More leading."], roads: [15, "roadmaps for managers and leads"] }
  };

  /* Calendar and pings */
  var cal = document.getElementById("cal"), H0 = 9, H1 = 18;
  for (var hr = H0; hr <= H1; hr++) {
    var d = document.createElement("div"); d.className = "hr";
    d.style.top = ((hr - H0) / (H1 - H0) * 100) + "%"; d.textContent = (hr > 12 ? hr - 12 : hr) + (hr >= 12 ? " pm" : " am");
    cal.appendChild(d);
  }
  var mtgEls = [0, 1, 2, 3, 4, 5].map(function () { var e = document.createElement("div"); e.className = "mtg"; cal.appendChild(e); return e; });
  var pings = document.getElementById("pings");
  var pingEls = [0, 1, 2, 3].map(function (i) { var e = document.createElement("div"); e.className = "ping"; e.style.top = (44 + i * 44) + "px"; pings.appendChild(e); return e; });
  var WEEKDAYS = ["Monday", "Tuesday", "Wednesday", "Thursday", "Friday"];
  var LIVES = [["College student", "student"], ["Engineer", "engineer"], ["Manager", "manager"]];
  document.getElementById("htrack").innerHTML = WEEKDAYS.map(function (wd, i) {
    return '<article class="day three"><div class="dn">' + wd + "</div>" + LIVES.map(function (l) {
      var FRI3 = { student: { small: "Evening", what: "Viva tomorrow, two assignments, a club call. The evening holds two.", stamp: "What can wait, waits" },
        engineer: { small: "Evening", what: "Six tickets left. The evening holds two.", stamp: "What can wait, waits" },
        manager: { small: "Evening", what: "Five follow-ups and a review. The evening holds two.", stamp: "What can wait, waits" } };
      var d = i === 4 ? FRI3[l[1]] : PERSONAS[l[1]].days[i];
      return '<div class="life"><span class="who">' + l[0] + " · " + d.small.replace(/^.*· /, "").replace(/^During the /, "") + '</span><p class="lw">' + d.what + '</p><span class="stamp">' + d.stamp + "</span></div>";
    }).join("") + "</article>";
  }).join("");
  var dayEls = Array.prototype.slice.call(document.querySelectorAll(".day"));

  /* Statement words and headline letters */
  var st = document.getElementById("statement"), statementTween = null;
  function setStatement(text) {
    st.innerHTML = text.split(" ").map(function (w) { return '<span class="w">' + w + "</span>"; }).join("");
    if (window.gsap && window.ScrollTrigger && gsap.plugins && ScrollTrigger.getAll) bindStatement();
  }
  function bindStatement() {
    if (statementTween) { statementTween.scrollTrigger && statementTween.scrollTrigger.kill(); statementTween.kill(); }
    statementTween = gsap.fromTo("#statement .w", { opacity: 0.14 }, { opacity: 1, stagger: 0.08, ease: "none", scrollTrigger: { trigger: "#statement", start: "top 78%", end: "bottom 40%", scrub: true } });
  }
  function splitLetters(root) {
    root.querySelectorAll(".split").forEach(function (el) {
      el.innerHTML = el.textContent.split(" ").map(function (word) {
        return '<span class="wd">' + word.split("").map(function (c) { return '<span class="ch">' + c + "</span>"; }).join("") + "</span>";
      }).join(" ");
    });
  }
  var headline = document.getElementById("headline");
  function setHeadline(h, animate) {
    headline.innerHTML = '<span class="split">' + h[0] + '</span> <span class="split c">' + h[1] + '</span><br><span class="split">' + h[2] + "</span>";
    splitLetters(headline);
    if (animate && window.gsap && !still) gsap.from("#headline .ch", { yPercent: 100, opacity: 0, duration: .9, ease: "expo.out", stagger: 0.014 });
  }
  splitLetters(headline);

  /* ---------- The world: the day's blocks lie in the grass, then rise into a cloud ---------- */
  function smooth(a, b, x) { var k = Math.min(1, Math.max(0, (x - a) / (b - a))); return k * k * (3 - 2 * k); }
  // The 3D world arrives in its own file, after the words and buttons already work.
  var lastLift = 0, lastHour = null, stub = { setLift: function (p) { lastLift = p; }, setHour: function (h) { lastHour = h; }, scatter: function () {}, setTags: function () {}, sortWeek: function () {} };
  var land = stub, land2 = stub, lastTags = null;
  initDaylight(function (hour) { land.setHour(hour); land2.setHour(hour); });
  import("../cinema/world.js").then(function (m) {
    land = m.createWorld(document.getElementById("land"), { lift: lastLift, tagLayer: document.getElementById("tags1") });
    land2 = m.createWorld(document.getElementById("land2"), { lift: 1, fixed: true, cloudY: 1.55, lookSmall: 3.6, cloudYSmall: 2.2, tagLayer: document.getElementById("tags2") });
    if (lastHour != null) { land.setHour(lastHour); land2.setHour(lastHour); }
    if (lastTags) land.setTags(lastTags);
    land.setLift(lastLift);
  });

  // Three beats: the day in the grass and then in a storm; Saekhi sorts it into a week; Saekhi carries it.
  var skipBtn = document.getElementById("skip"), headA = document.getElementById("headA"), headM = document.getElementById("headM"), headB = document.getElementById("headB");
  var pinEl = document.querySelector(".storm .pin"), atEnd = false, factsEl = document.getElementById("facts");
  function beat(el, inAt, outAt, p) {
    var i = smooth(inAt, inAt + 0.08, p), o = outAt == null ? 0 : smooth(outAt, outAt + 0.08, p), v = i * (1 - o);
    el.style.opacity = String(v); el.style.transform = "translateY(" + ((1 - i) * 30 - o * 30) + "px)";
    return v;
  }
  function storyAt(p) {
    var lift = Math.min(1, p / 0.92);
    land.setLift(lift);
    var a = 1 - smooth(0.08, 0.16, lift);
    headA.style.opacity = String(a); headA.style.transform = "translateY(" + (-(1 - a) * 30) + "px)";
    factsEl.style.opacity = String(a); factsEl.style.pointerEvents = a > 0.5 ? "auto" : "none";
    headA.style.pointerEvents = a > 0.5 ? "auto" : "none";
    beat(headM, 0.26, 0.6, lift);
    var b = beat(headB, 0.76, null, lift);
    headB.style.pointerEvents = b > 0.5 ? "auto" : "none";
    skipBtn.style.visibility = p > 0.6 ? "hidden" : "visible";
    atEnd = lift > 0.97; pinEl.classList.toggle("tappable", atEnd);
  }
  // Tap the floating cloud: it scatters, and Saekhi puts it back together.
  pinEl.addEventListener("click", function (e) { if (atEnd && !e.target.closest("a,button")) land.scatter && land.scatter(); });
  document.getElementById("foot").addEventListener("click", function (e) { if (!e.target.closest("a,button,form")) land2.scatter && land2.scatter(); });

  /* Your own week, sorted by Saekhi's own reader (the core, compiled to run in
     the browser: public/brain/, the extension's build). Each thing goes to the
     day it names in the next five days; a thing that names no day, or a later
     one, waits beside the week and is never placed on a guess. Nothing typed
     leaves the page. */
  var brain = null;
  function loadBrain() {
    if (brain) return brain;
    var src = ["", "brain", "brain.js"].join("/");
    brain = import(/* @vite-ignore */ src).then(function (m) { return m.default({ module_or_path: "/brain/brain_bg.wasm" }).then(function () { return m; }); });
    return brain;
  }
  /* Try it: the reader's own words, read by the core's intentionRead and laid
     into their next five days. A thing that names no day, or a later one,
     stays to one side - never placed on a guess. Nothing leaves the page. */
  var dform = document.getElementById("dform"), din = document.getElementById("din"), dweek = document.getElementById("dweek"), dnote = document.getElementById("dnote");
  function esc2(x) { return String(x).replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/"/g, "&quot;"); }
  function sortDemo() {
    var parts = din.value.split(/[,\n;]+/).map(function (x) { return x.trim(); }).filter(Boolean).slice(0, 12);
    if (!parts.length) { dnote.textContent = "Type a few things, separated by commas."; return; }
    var btn = dform.querySelector("button"); btn.disabled = true; dweek.classList.add("busy");
    loadBrain().then(function (m) {
      var now = new Date(), start = new Date(now.getFullYear(), now.getMonth(), now.getDate()).getTime(), off = -now.getTimezoneOffset();
      var days = [0, 1, 2, 3, 4].map(function (k) { var d = new Date(start + k * 86400000 + 3600000); return { name: k === 0 ? "Today" : k === 1 ? "Tomorrow" : d.toLocaleDateString([], { weekday: "long" }), date: d.toLocaleDateString([], { day: "numeric", month: "short" }), items: [] }; });
      var aside = [], list = [];
      parts.forEach(function (text) {
        var r = null; try { r = JSON.parse(m.intentionRead(text, now.getTime(), off)); } catch (err) { r = null; }
        var when = r && (r.planned_ms || r.due_ms), title = r && r.title ? r.title : text, k = -1;
        if (when) { k = Math.floor((when - start) / 86400000); if (k < 0 || k > 4) k = -1; }
        var it = { title: title, heard: r && r.said, when: when, allDay: r && r.all_day, due: r && r.deadline };
        if (k >= 0) days[k].items.push(it); else aside.push(it);
        list.push([title, k]);
      });
      days.forEach(function (d) { d.items.sort(function (x, y) { return (x.allDay ? 0 : x.when) - (y.allDay ? 0 : y.when); }); });
      var n = 0;
      function card(it) {
        var t = it.due ? '<span class="tag due">Due</span>' : it.allDay ? '<span class="tag">All day</span>' : '<span class="tm">' + new Date(it.when).toLocaleTimeString([], { hour: "numeric", minute: "2-digit" }) + "</span>";
        return '<li style="--d:' + (n++ * 70) + 'ms">' + (it.when ? t : "") + '<b>' + esc2(it.title) + "</b>" + (it.heard ? '<small>heard \u201c' + esc2(it.heard) + "\u201d</small>" : "") + "</li>";
      }
      dweek.innerHTML = '<div class="dcols">' + days.map(function (d) {
        return '<div class="dcol' + (d.items.length ? "" : " empty") + '"><h4>' + d.name + "<span>" + d.date + "</span></h4><ul>" + d.items.map(card).join("") + "</ul></div>";
      }).join("") + "</div>" + (aside.length ? '<div class="daside"><h4>No day said</h4><ul>' + aside.map(card).join("") + "</ul></div>" : "");
      var placed = list.length - aside.length;
      dnote.textContent = placed + " of " + list.length + " placed in your next five days" + (aside.length ? "; " + aside.length + " kept to one side, because " + (aside.length > 1 ? "they name" : "it names") + " no day Saekhi can place." : ".");
      land2.sortWeek && land2.sortWeek(list);
    }).catch(function () { dnote.textContent = "Saekhi's engine didn't load. Try again in a moment."; })
      .then(function () { btn.disabled = false; dweek.classList.remove("busy"); });
  }
  dform.addEventListener("submit", function (e) { e.preventDefault(); sortDemo(); });
  document.querySelectorAll("#dchips button").forEach(function (b) {
    b.addEventListener("click", function () { din.value = (din.value.trim() ? din.value.trim().replace(/,\s*$/, "") + ", " : "") + b.textContent; b.disabled = true; sortDemo(); });
  });
  // the sample runs by itself the first time the demo comes near the screen
  new IntersectionObserver(function (es, ob) { if (es[0].isIntersecting) { ob.disconnect(); sortDemo(); } }, { rootMargin: "300px 0px" }).observe(document.getElementById("try"));

  /* Apply a persona: words, problems and theme */
  var picker = document.getElementById("picker") || document.createElement("div");
  var chip = document.getElementById("whoChip"), menu = document.getElementById("whoMenu"), toastEl = document.getElementById("toast"), toastTimer = 0;
  var NAMES = { general: "Everyone", student: "College student", engineer: "Engineer", manager: "Manager" };
  var TOLD = { general: "This page is about everyone again", student: "This page is now a college student's", engineer: "This page is now an engineer's", manager: "This page is now a manager's" };
  function toast(text) { toastEl.textContent = text; toastEl.classList.add("on"); clearTimeout(toastTimer); toastTimer = setTimeout(function () { toastEl.classList.remove("on"); }, 2400); }
  function setHTML(id, html) { document.getElementById(id).innerHTML = html; }
  function apply(key, fromTap) {
    var v = PERSONAS[key] || PERSONAS.general, ex = EXTRA[key] || EXTRA.general;
    root.setAttribute("data-who", key);
    lastTags = TAGS[key] || TAGS.general; land.setTags(lastTags);
    setStatement(ex.load);
    document.getElementById("closeLine").innerHTML = ex.close[0] + "<br><span>" + ex.close[1] + "</span>";
    var rn = document.getElementById("roadNum"); rn.textContent = ex.roads[0];
    document.getElementById("roadLabel").textContent = ex.roads[1];
    fillTrack("m1", v.slips, "slip"); fillTrack("m2", v.slips.slice().reverse(), "slip"); fillTrack("m3", v.roles, "role");
    setHTML("corpLabel", v.corpLabel); setHTML("corpTitle", v.corpTitle); setHTML("corpLead", v.corpLead);
    v.mtgs.forEach(function (m, i) {
      var e = mtgEls[i]; e.className = "mtg" + (m[4] ? " now" : "");
      e.style.top = "calc(" + ((m[0] - H0) / (H1 - H0) * 100) + "% + 2px)";
      e.style.height = "calc(" + ((m[1] - m[0]) / (H1 - H0) * 100) + "% - 4px)";
      e.innerHTML = m[2] + (m[3] ? "<small>" + m[3] + "</small>" : "");
    });
    setHTML("pingsTitle", v.pingsTitle);
    v.pings.forEach(function (pg, i) { pingEls[i].innerHTML = "<small>" + pg[0] + "</small>" + pg[1]; });
    setHTML("replyText", v.reply); setHTML("ask", v.ask); setHTML("bar3", v.bar3); setHTML("rolesLine", v.rolesLine);
    setHTML("solveLabel", v.solveLabel); setHTML("solveTitle", v.solveTitle);
    setHTML("sgrid", v.solve.map(function (s) { return '<article class="scard"><span class="shine"></span><p class="prob">' + s[0] + "</p><h3>" + s[1] + '</h3><p class="ans">' + s[2] + "</p>" + (s[3] ? '<div class="ex">' + s[3].map(function (e) { return "<span>" + e + "</span>"; }).join("") + "</div>" : "") + "</article>"; }).join(""));
    bindCards();
    picker.querySelectorAll("button").forEach(function (b) { b.setAttribute("aria-pressed", b.dataset.who === key ? "true" : "false"); });
    document.getElementById("whoName").textContent = NAMES[key] || NAMES.general;
    menu.querySelectorAll("button").forEach(function (b) { b.setAttribute("aria-pressed", b.dataset.who === key ? "true" : "false"); });
    if (fromTap) { try { localStorage.setItem("saekhi-who", key); } catch (e) {} }
    if (window.ScrollTrigger) ScrollTrigger.refresh();
  }
  function bindCards() {
    document.querySelectorAll(".scard").forEach(function (c) {
      c.addEventListener("pointermove", function (e) {
        var r = c.getBoundingClientRect(), x = (e.clientX - r.left) / r.width, y = (e.clientY - r.top) / r.height;
        c.style.transform = "rotateY(" + ((x - .5) * 8) + "deg) rotateX(" + ((.5 - y) * 8) + "deg)";
        c.style.setProperty("--mx", x * 100 + "%"); c.style.setProperty("--my", y * 100 + "%");
      });
      c.addEventListener("pointerleave", function () { c.style.transform = ""; });
    });
  }
  picker.querySelectorAll("button").forEach(function (b) {
    b.addEventListener("click", function () {
      apply(b.dataset.who, true); toast(TOLD[b.dataset.who]);
      var to = document.querySelector(".corp");
      setTimeout(function () { if (window.lenisRef) window.lenisRef.scrollTo(to, { offset: -40 }); else to.scrollIntoView({ behavior: "smooth" }); }, 250);
    });
  });
  /* Switch whose page it is from anywhere, without losing your place. */
  function openMenu(open) {
    menu.hidden = !open; chip.setAttribute("aria-expanded", open ? "true" : "false");
    if (open) (menu.querySelector('[aria-pressed="true"]') || menu.querySelector("button")).focus();
  }
  chip.addEventListener("click", function (e) { e.stopPropagation(); openMenu(menu.hidden); });
  menu.querySelectorAll("button").forEach(function (b) {
    b.addEventListener("click", function () {
      var changed = root.getAttribute("data-who") !== b.dataset.who;
      apply(b.dataset.who, true); openMenu(false); chip.focus();
      if (changed) toast(TOLD[b.dataset.who]);
    });
  });
  document.addEventListener("click", function (e) { if (!menu.hidden && !menu.contains(e.target)) openMenu(false); });
  document.addEventListener("keydown", function (e) { if (e.key === "Escape" && !menu.hidden) { openMenu(false); chip.focus(); } });

  /* Every join button opens the form where you are; without a dialog, it is a link to the form at the end. */
  var sheet = document.getElementById("sheet");
  function openSheet(e) {
    if (!sheet || typeof sheet.showModal !== "function") return;
    e.preventDefault(); e.stopImmediatePropagation();
    sheet.showModal(); if (window.lenisRef) window.lenisRef.stop();
    setTimeout(function () { sheet.querySelector('input[type="email"]').focus(); }, 60);
  }
  document.querySelectorAll('a[href="#join"]').forEach(function (a) { a.addEventListener("click", openSheet); });
  if (sheet) {
    document.getElementById("sheetClose").addEventListener("click", function () { sheet.close(); });
    sheet.addEventListener("click", function (e) { if (e.target === sheet) sheet.close(); });
    sheet.addEventListener("close", function () { if (window.lenisRef) window.lenisRef.start(); });
  }

  /* Skip the opening: straight to the moment Saekhi has carried it. */
  document.getElementById("skip").addEventListener("click", function () {
    var s = document.getElementById("storm"), y = s.offsetTop + 0.74 * (s.offsetHeight - innerHeight);
    if (window.lenisRef) window.lenisRef.scrollTo(y, { duration: 1.4 }); else scrollTo({ top: y, behavior: still ? "auto" : "smooth" });
  });
  var progEl = document.getElementById("prog");
  function progress() { var h = document.documentElement.scrollHeight - innerHeight; progEl.style.transform = "scaleX(" + (h > 0 ? Math.min(1, scrollY / h) : 0) + ")"; }
  addEventListener("scroll", progress, { passive: true }); progress();
  /* The visitor's own time, read from the browser's clock only. */
  function hm(d) { return d.toLocaleTimeString([], { hour: "numeric", minute: "2-digit" }); }
  function tick() { var d = new Date(); document.getElementById("kicker").textContent = d.toLocaleDateString([], { weekday: "long" }) + ", " + hm(d); }
  tick(); setInterval(tick, 20000);
  /* What it does, what is being built, what is next, and the fair questions:
     all from src/content/home.ts, the one inventory the guide reads too. */
  (function () {
    function esc(x) { return String(x).replace(/&/g, "&amp;").replace(/</g, "&lt;"); }
    document.getElementById("allGrid").innerHTML = EVERYTHING.map(function (g) {
      var more = g.items.length - 4;
      return '<article class="acard"><h3>' + esc(g.title) + '<span>' + g.items.length + '</span></h3><p>' + esc(g.what) + '</p><ul>' + g.items.map(function (it, i) { return "<li" + (i >= 4 ? ' class="extra"' : "") + ">" + esc(it) + "</li>"; }).join("") + "</ul>" +
        (more > 0 ? '<button type="button" class="amore" aria-expanded="false">' + more + " more</button>" : "") + "</article>";
    }).join("");
    document.querySelectorAll(".amore").forEach(function (b) {
      var n = b.textContent;
      b.addEventListener("click", function () { var open = b.closest(".acard").classList.toggle("open"); b.setAttribute("aria-expanded", open ? "true" : "false"); b.textContent = open ? "Show less" : n; if (window.ScrollTrigger) ScrollTrigger.refresh(); });
    });
    ["allCount", "roadNow", "factCount"].forEach(function (id) { var el = document.getElementById(id); el.textContent = EVERYTHING_COUNT; if (el.dataset.count) el.dataset.count = EVERYTHING_COUNT; });
    document.getElementById("roadBuild").innerHTML = BUILDING.map(function (x) { return "<li>" + esc(x) + "</li>"; }).join("");
    document.getElementById("roadNext").innerHTML = COMING.map(function (x) { return "<li>" + esc(x) + "</li>"; }).join("");
    var qs = document.getElementById("qs"), have = {};
    qs.querySelectorAll("summary").forEach(function (sm) { have[sm.textContent.trim().toLowerCase()] = 1; });
    var skip = { "does saekhi read my messages or my screen?": 1, "why not a calendar or a to-do app?": 1, "which phones?": 1, "is saekhi free?": 1, "is saekhi a chatbot?": 1, "who is saekhi for?": 1 };
    FAQ.forEach(function (f) {
      var k = f.q.toLowerCase(); if (have[k] || skip[k]) return;
      var d = document.createElement("details"); d.innerHTML = "<summary>" + esc(f.q) + "</summary><p>" + esc(f.a) + "</p>"; qs.appendChild(d);
    });
  })();

  var start = "general";
  try { var saved = localStorage.getItem("saekhi-who"); if (saved && PERSONAS[saved]) start = saved; } catch (e) {}
  apply(start, false);
  storyAt(0);

  if (!window.gsap || !window.ScrollTrigger) {
    addEventListener("scroll", function () { var r = document.getElementById("storm").getBoundingClientRect(); storyAt(Math.min(1, Math.max(0, -r.top / (r.height - innerHeight)))); }, { passive: true });
    return;
  }
  gsap.registerPlugin(ScrollTrigger);

  if (window.Lenis && !still) {
    var lenis = new Lenis({ lerp: 0.085 }); window.lenisRef = lenis;
    lenis.on("scroll", ScrollTrigger.update);
    gsap.ticker.add(function (time) { lenis.raf(time * 1000); });
    gsap.ticker.lagSmoothing(0);
    document.querySelectorAll('a[href^="#"]:not([href="#join"])').forEach(function (a) { a.addEventListener("click", function (e) { var id = a.getAttribute("href"); if (id.length > 1) { e.preventDefault(); lenis.scrollTo(id); } }); });
  }

  if (!still) gsap.from("#headline .ch", { yPercent: 100, opacity: 0, duration: 1.1, ease: "expo.out", stagger: 0.018, delay: 0.1 });
  ScrollTrigger.create({ trigger: "#storm", start: "top top", end: "bottom bottom", scrub: true, onUpdate: function (s) { storyAt(s.progress); } });

  var skews = document.querySelectorAll(".skew");
  ScrollTrigger.create({ onUpdate: function (s) { var v = Math.max(-6, Math.min(6, s.getVelocity() / 400)); skews.forEach(function (el) { el.style.transform = "skewX(" + (-v) + "deg)"; }); } });

  bindStatement();

  var track = document.getElementById("htrack"), wdots = Array.prototype.slice.call(document.querySelectorAll("#wdots li"));
  wdots[0].classList.add("on");
  var slide = gsap.to(track, { x: function () { return -(track.scrollWidth - innerWidth); }, ease: "none",
    scrollTrigger: { trigger: "#week", pin: true, scrub: 1, start: "top top", end: function () { return "+=" + (track.scrollWidth - innerWidth); }, invalidateOnRefresh: true,
      onUpdate: function () {
        var mid = innerWidth * 0.45, best = 0, bd = 1e9;
        dayEls.forEach(function (d, i) { var r = d.getBoundingClientRect(), dd = Math.abs(r.left + r.width / 2 - mid); if (dd < bd) { bd = dd; best = i; } });
        wdots.forEach(function (d, i) { d.classList.toggle("on", i === best); });
      } } });
  /* The bar: a soft ground once the page has moved, in the band's colours over the week. */
  var barEl = document.querySelector(".bar");
  var stormEl = document.getElementById("storm"), footEl = document.getElementById("foot"), weekEl = document.getElementById("week");
  function barOverSky() {
    var stormEnd = stormEl.getBoundingClientRect().bottom, footTop = footEl.getBoundingClientRect().top;
    var overSky = stormEnd > 60, atFoot = footTop < 60;
    barEl.classList.toggle("sky", overSky || atFoot);
    barEl.classList.toggle("atfoot", atFoot);
    barEl.classList.toggle("solid", !overSky && !atFoot);
    var wk = weekEl.getBoundingClientRect(); barEl.classList.toggle("on-band", wk.top < 60 && wk.bottom > 60);
  }
  addEventListener("scroll", barOverSky, { passive: true }); barOverSky();

  dayEls.forEach(function (day) {
    gsap.timeline({ scrollTrigger: { trigger: day, containerAnimation: slide, start: "left 66%", end: "left 26%", scrub: true } })
      .to(day.querySelectorAll(".lw"), { opacity: 0.45, duration: 0.3, stagger: 0.15 })
      .to(day.querySelectorAll(".stamp"), { opacity: 1, scale: 1, duration: 0.4, stagger: 0.15, ease: "back.out(1.6)" }, "<0.1");
  });

  gsap.timeline({ scrollTrigger: { trigger: "#calScene", start: "top top", end: "bottom bottom", scrub: 1 } })
    .to(mtgEls, { opacity: 1, y: 0, stagger: 0.25, duration: 0.5, ease: "power3.out" })
    .to(pingEls, { opacity: 1, x: 0, stagger: 0.25, duration: 0.4 }, "+=0.2")
    .to(pingEls, { opacity: 0, y: 120, scale: 0.7, stagger: 0.05, duration: 0.4 }, "+=0.3")
    .to("#reply", { opacity: 1, y: 0, duration: 0.4, ease: "power3.out" }, "<0.2")
    .fromTo(["#w1", "#w2", "#w3"], { scaleX: 1 }, { scaleX: function (i) { return [0.45, 0.7, 0.55][i]; }, duration: 0.6, stagger: 0.1 }, "+=0.2")
    .to("#verdict", { opacity: 1, duration: 0.3 });

  gsap.from("#sgrid", { y: 50, opacity: 0, duration: 1, ease: "expo.out", scrollTrigger: { trigger: "#sgrid", start: "top 85%" } });

  document.querySelectorAll("[data-count]").forEach(function (b) {
    var to = +b.dataset.count, o = { v: 0 };
    gsap.to(o, { v: to, duration: 1.6, ease: "power3.out", scrollTrigger: { trigger: b, start: "top 85%" }, onUpdate: function () { b.textContent = Math.round(o.v); } });
  });

  gsap.from(".close h2", { yPercent: 20, opacity: 0, duration: 1.2, ease: "expo.out", scrollTrigger: { trigger: ".close", start: "top 75%" } });
  var mg = document.getElementById("magnet");
  mg.addEventListener("pointermove", function (e) { var r = mg.getBoundingClientRect(); mg.style.transform = "translate(" + ((e.clientX - r.left - r.width / 2) * .2) + "px," + ((e.clientY - r.top - r.height / 2) * .3) + "px)"; });
  mg.addEventListener("pointerleave", function () { mg.style.transform = ""; });
  addEventListener("load", function () { ScrollTrigger.refresh(); });
})();



/* The waitlist: the same contract as src/lib/waitlist.ts. Without scripts the
   form posts as a plain form and the page comes back with ?waitlist=... */
(function () {
  var store = { android: "the Play Store", iphone: "the App Store" };
  var main = document.getElementById("wl");
  function sayIn(form, text, kind) { var note = form.querySelector(".note"); note.textContent = text; note.className = "note" + (kind ? " " + kind : ""); }
  var say = function (text, kind) { if (main) sayIn(main, text, kind); };
  var back = new URLSearchParams(location.search).get("waitlist");
  if (back) {
    var n = Number(back);
    if (Number.isInteger(n) && n > 0) say("You're on the list, #" + n + ". We'll write once, when Saekhi is out.", "ok");
    else if (back === "email") say("That email doesn't look right. Try again?", "err");
    else say("The list couldn't be reached. Write to hello@saekhi.com and we'll add you.", "err");
  }
  document.querySelectorAll("form.wl").forEach(function (form) {
  var say = function (text, kind) { sayIn(form, text, kind); };
  form.addEventListener("submit", async function (e) {
    e.preventDefault();
    var btn = form.querySelector("button");
    var email = form.email.value.trim();
    var platform = form.querySelector('input[name="platform"]:checked').value;
    var beta = platform === "android" && form.beta.checked;
    if (form.website.value) return;
    btn.disabled = true; say("Adding you…");
    try {
      var r = await fetch("/api/waitlist", { method: "POST", headers: { "content-type": "application/json" }, body: JSON.stringify({ email: email, platform: platform, beta: beta }) });
      var b = await r.json().catch(function () { return null; });
      if (b && b.ok) say((b.already ? "You're already on the list" : "You're on the list") + (b.position ? ", #" + b.position : "") + ". We'll write once, on the day Saekhi is in " + store[platform] + "." + (beta ? " Your beta invite comes sooner." : ""), "ok");
      else if (b && b.error === "email") say("That email doesn't look right. Try again?", "err");
      else say("The list couldn't be reached. Write to hello@saekhi.com and we'll add you.", "err");
    } catch (err) {
      say("You seem to be offline. Try again in a moment.", "err");
    }
    btn.disabled = false;
  });
  });
})();
