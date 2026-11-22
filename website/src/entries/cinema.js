// saekhi.com's home page behaviour (see src/cinema/cinema.css for what the page is).
// The libraries come from npm and are bundled; the page logic is the prototype's.
import gsap from "gsap";
import { ScrollTrigger } from "gsap/ScrollTrigger";
import Lenis from "lenis";
import "@fontsource-variable/inter-tight";
import "../cinema/cinema.css";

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
    for (var k = 0; k < 2; k++) words.forEach(function (w, i) {
      h += mode === "slip" ? (i % 2 ? "<span><s>" + w + "</s></span>" : "<span><b>·</b> " + w + "</span>") : "<span>" + w + "</span>";
    });
    el.innerHTML = h;
  }

  /* ---------- Four weeks. Every Saekhi action in each is in the beta. ---------- */
  var FRI = { small: "Evening", what: "Seven things left. The evening holds three.", stamp: "What can wait, waits", did: "Nothing due today was moved. The rest got a free time next week." };
  var PERSONAS = {
    general: {
      chip: "Anyone", kicker: "A personal assistant on your phone", next: "Send the deck",
      labels: ["Deck @ 6", "Call Riya", "Form · Fri 5pm", "Review moved", "Invoice 4471", "Stand-up 9:30", "Read: Raft", "Numbers by EOD", "Dentist", "Dinner Sun", "Vendor review?", "Reply to Arjun"],
      slips: ["Follow-up never sent", "Deadline in a screenshot", "Three people waiting", "Said yes too fast", "Read it, lost it", "Where did I write that", "The week vanished", "Reply owed since Monday"],
      days: null,
      afterWeek: "Recognised your week in there? Saekhi is free in the beta.",
      corpLabel: "For everyone in back-to-back meetings", corpTitle: "Back-to-back?<br><span>Built for that.</span>",
      corpLead: "Your calendar runs the day. Saekhi plans what's left around it, speaks for you while you're in a room, and weighs every new ask before you take it on.",
      mtgs: [[9.5, 10, "Stand-up", "15 min · team"], [10.5, 11.5, "Design review", "Room 4"], [12, 12.5, "1:1 with Arjun", ""], [14, 15.5, "Quarterly review", "You're presenting", 1], [16, 16.5, "Vendor call", ""], [17, 17.5, "Hiring sync", ""]],
      pingsTitle: "While you're in the 2 pm",
      pings: [["WhatsApp · Riya", "Call me when you're out?"], ["Messages · Dev", "Need your numbers before EOD"], ["Telegram · Finance", "Invoice 4471 to approve"], ["WhatsApp · Mum", "Dinner Sunday?"]],
      reply: "In a meeting till 3:30, will call you after.", ask: "What if I start the vendor review, weekdays 2 hours a day?", bar3: "Time to learn",
      roles: ["System design", "The Ledger", "Product management", "Go to market", "Speaking to a room", "Diagnosing a live system", "Every Pattern", "LLM engineering", "Writing well", "Money at Scale", "DevOps and SRE", "Statistics"],
      rolesLine: "65 roadmaps for engineers and managers. What you learn comes back just before you'd forget it.",
      solveLabel: "The problems, and what Saekhi does", solveTitle: "What it takes off your plate.",
      solve: [
        ["Things arrive in a dozen apps", "It catches.", "Share from any app, keep a screenshot, say it out loud. Dates, links and numbers are pulled out for you."],
        ["A list isn't a day", "It plans.", "Today around your calendar's busy hours, with one thing to do next and the reason why."],
        ["The day goes sideways", "It keeps up.", "Reminders ring when you said. What can wait, waits. Nothing is lost after a quiet week."],
        ["No time to get better", "It grows you.", "Roadmaps for your field, and what you learn comes back just before you'd forget it."]]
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
      close: ["Less on your mind.", "More in it."], roads: [83, "roadmaps, from exams to the balance sheet"], motion: { speed: 1, shape: "dot", size: 1 } },
    student: { head: ["Your semester is", "too much", "to carry."], pain: "Notices in photos, attendance at 74%, mid-sems and placements in the same month.", load: "A head holds about four things at once. A semester hands you hundreds: classes, labs, mid-sems, placements. It isn't you. It's the load, and Saekhi carries it so you can learn.",
      close: ["Less chasing.", "More learning."], roads: [65, "roadmaps for placements, exams and your subjects"], motion: { speed: 1.7, shape: "dot", size: .8 } },
    engineer: { head: ["Your sprint is", "too much", "to carry."], pain: "Tickets, reviews, pings and a release, all before lunch.", load: "A head holds about four things at once. A sprint hands you hundreds: tickets, reviews, pings, releases. It isn't you. It's the load, and Saekhi carries it so you can build.",
      close: ["Less switching.", "More building."], roads: [60, "roadmaps for engineers"], motion: { speed: .9, shape: "pixel", size: 1.1 } },
    manager: { head: ["Your calendar is", "too much", "to carry."], pain: "Nine meetings, three people waiting, and a deck due at six.", load: "A head holds about four things at once. A quarter hands you hundreds: meetings, approvals, people waiting on you. It isn't you. It's the load, and Saekhi carries it so you can lead.",
      close: ["Fewer loose ends.", "More leading."], roads: [15, "roadmaps for managers and leads"], motion: { speed: .45, shape: "dot", size: 1.6 } }
  };
  var MOTION = EXTRA.general.motion;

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
  var dayEls = Array.prototype.slice.call(document.querySelectorAll(".day"));
  PERSONAS.general.days = dayEls.map(function (d) { return { small: d.querySelector(".what small").textContent, what: d.querySelector(".what").lastChild.textContent, stamp: d.querySelector(".stamp").textContent, did: d.querySelector(".did").textContent }; });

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

  /* ---------- The storm ---------- */
  var canvas = document.getElementById("sky"), ctx = canvas.getContext("2d");
  var dpr = Math.min(2, window.devicePixelRatio || 1), W = 0, H = 0, N = small ? 120 : 240, P = [];
  function resize() { W = canvas.clientWidth; H = canvas.clientHeight; canvas.width = W * dpr; canvas.height = H * dpr; ctx.setTransform(dpr, 0, 0, dpr, 0, 0); }
  resize(); addEventListener("resize", resize);
  for (var i = 0; i < N; i++) P.push({ x: Math.random() * W, y: Math.random() * H, a: Math.random() * 6.28, s: .25 + Math.random() * .8, r: .8 + Math.random() * 1.6, label: null, ph: Math.random() * 6.28 });
  function hex(v) { v = v.trim().replace("#", ""); return [parseInt(v.slice(0, 2), 16), parseInt(v.slice(2, 4), 16), parseInt(v.slice(4, 6), 16)]; }
  var CH = [226, 132, 106], CA = [138, 164, 255], BG3 = "#181c2a", FG = "#eef0f6";
  function readColors() { var cs = getComputedStyle(root); CH = hex(cs.getPropertyValue("--chaos")); CA = hex(cs.getPropertyValue("--accent")); BG3 = cs.getPropertyValue("--bg3").trim(); FG = cs.getPropertyValue("--fg").trim(); }
  var prog = 0, t = 0, running = true;
  function smooth(a, b, x) { var k = Math.min(1, Math.max(0, (x - a) / (b - a))); return k * k * (3 - 2 * k); }
  function lerp(a, b, k) { return a + (b - a) * k; }
  function mix(c1, c2, k) { return "rgb(" + Math.round(lerp(c1[0], c2[0], k)) + "," + Math.round(lerp(c1[1], c2[1], k)) + "," + Math.round(lerp(c1[2], c2[2], k)) + ")"; }
  function roundRect(x, y, w, h, r) { ctx.beginPath(); ctx.moveTo(x + r, y); ctx.arcTo(x + w, y, x + w, y + h, r); ctx.arcTo(x + w, y + h, x, y + h, r); ctx.arcTo(x, y + h, x, y, r); ctx.arcTo(x, y, x + w, y, r); ctx.closePath(); }
  function frame() {
    if (!running) return;
    t += 0.016; ctx.clearRect(0, 0, W, H);
    var g = smooth(0.18, 0.55, prog), c = smooth(0.62, 0.9, prog);
    var cols = small ? 8 : 16, rows = Math.ceil(N / cols);
    var gw = Math.min(W * 0.76, 1000), gh = Math.min(H * 0.42, 340), gx = (W - gw) / 2, gy = H * 0.5 - gh / 2 + 30;
    ctx.font = "500 11px Inter, Arial, sans-serif";
    for (var i = 0; i < P.length; i++) {
      var p = P[i];
      if (!still) {
        p.a += Math.sin(t * 0.6 + p.ph) * 0.025;
        p.x += Math.cos(p.a) * p.s * MOTION.speed * (1 - g); p.y += Math.sin(p.a) * p.s * MOTION.speed * (1 - g);
        if (p.x < -20) p.x = W + 20; if (p.x > W + 20) p.x = -20; if (p.y < -20) p.y = H + 20; if (p.y > H + 20) p.y = -20;
      }
      var tx = gx + (i % cols) / (cols - 1) * gw, ty = gy + Math.floor(i / cols) / Math.max(1, rows - 1) * gh;
      var x = lerp(lerp(p.x, tx, g), W / 2, c), y = lerp(lerp(p.y, ty, g), H * 0.72 + 30, c);
      if (MOTION.shape === "pixel" && g < 0.5) { x = Math.round(x / 10) * 10; y = Math.round(y / 10) * 10; }
      var col = mix(CH, CA, g), alpha = (1 - c * 0.95) * 0.85;
      if (p.label && g < 0.98) {
        var w = ctx.measureText(p.label).width + 18;
        ctx.globalAlpha = (1 - g) * alpha;
        ctx.fillStyle = BG3; roundRect(x - w / 2, y - 12, w, 24, 12); ctx.fill();
        ctx.strokeStyle = col; ctx.lineWidth = .8; ctx.stroke();
        ctx.fillStyle = FG; ctx.fillText(p.label, x - w / 2 + 9, y + 4);
      }
      ctx.globalAlpha = alpha * .9; ctx.fillStyle = col;
      var rr = lerp(p.r * MOTION.size, 2, g);
      if (MOTION.shape === "pixel" && g < 0.5) { ctx.fillRect(x - rr, y - rr, rr * 2, rr * 2); }
      else if (g > 0.5) { roundRect(x - rr * 1.6, y - rr, rr * 3.2, rr * 2, rr); ctx.fill(); }
      else { ctx.beginPath(); ctx.arc(x, y, rr, 0, 6.28); ctx.fill(); }
    }
    ctx.globalAlpha = 1;
    requestAnimationFrame(frame);
  }
  new IntersectionObserver(function (e) { var was = running; running = e[0].isIntersecting; if (running && !was) requestAnimationFrame(frame); }).observe(document.getElementById("storm"));

  var mind = document.getElementById("mind"), mlabel = document.getElementById("meterLabel"), picker = document.getElementById("picker");
  var headA = document.getElementById("headA"), headB = document.getElementById("headB"), nextcard = document.getElementById("nextcard");
  function storyAt(p) {
    prog = p;
    var climb = Math.round(smooth(0, 0.5, p) * 147), drop = smooth(0.62, 0.92, p);
    mind.textContent = drop > 0 ? Math.max(1, Math.round(lerp(147, 1, drop))) : Math.max(climb, 12);
    mind.style.color = drop > 0.5 ? "var(--ok)" : "var(--chaos)";
    mlabel.textContent = drop > 0.5 ? "On your mind now" : "On your mind";
    var a = smooth(0.42, 0.58, p), b = smooth(0.6, 0.75, p), n = smooth(0.86, 0.96, p);
    headA.style.opacity = String(1 - a); headA.style.transform = "translateY(" + (-a * 30) + "px)";
    headB.style.opacity = String(b); headB.style.transform = "translateY(" + ((1 - b) * 30) + "px)";
    headB.style.pointerEvents = b > 0.5 && n < 0.5 ? "auto" : "none";
    headB.querySelector("p").style.opacity = String(1 - smooth(0.84, 0.92, p));
    headB.querySelector(".btn").style.opacity = String(1 - smooth(0.84, 0.92, p));
    nextcard.style.opacity = String(n); nextcard.style.transform = "translateY(" + ((1 - n) * 24) + "px)";
    var pk = 1 - smooth(0.05, 0.16, p); picker.style.opacity = String(pk); picker.style.pointerEvents = pk < 0.3 ? "none" : "auto";
  }

  /* Apply a persona: words, problems and theme */
  var chip = document.getElementById("whoChip");
  function setHTML(id, html) { document.getElementById(id).innerHTML = html; }
  function apply(key, fromTap) {
    var v = PERSONAS[key] || PERSONAS.general, ex = EXTRA[key] || EXTRA.general;
    root.setAttribute("data-who", key);
    MOTION = ex.motion;
    setHeadline(ex.head, fromTap);
    document.getElementById("pain").textContent = ex.pain;
    setStatement(ex.load);
    document.getElementById("closeLine").innerHTML = ex.close[0] + "<br><span>" + ex.close[1] + "</span>";
    var rn = document.getElementById("roadNum"); rn.dataset.count = ex.roads[0]; rn.textContent = ex.roads[0];
    document.getElementById("roadLabel").textContent = ex.roads[1];
    readColors();
    v.labels.forEach(function (l, i) { if (P[i]) P[i].label = l; });
    fillTrack("m1", v.slips, "slip"); fillTrack("m2", v.slips.slice().reverse(), "slip"); fillTrack("m3", v.roles, "role");
    dayEls.forEach(function (d, i) { var x = v.days[i]; d.querySelector(".what").innerHTML = "<small>" + x.small + "</small>" + x.what; d.querySelector(".stamp").textContent = x.stamp; d.querySelector(".did").textContent = x.did; });
    setHTML("afterWeek", v.afterWeek); setHTML("corpLabel", v.corpLabel); setHTML("corpTitle", v.corpTitle); setHTML("corpLead", v.corpLead);
    v.mtgs.forEach(function (m, i) {
      var e = mtgEls[i]; e.className = "mtg" + (m[4] ? " now" : "");
      e.style.top = "calc(" + ((m[0] - H0) / (H1 - H0) * 100) + "% + 2px)";
      e.style.height = "calc(" + ((m[1] - m[0]) / (H1 - H0) * 100) + "% - 4px)";
      e.innerHTML = m[2] + (m[3] ? "<small>" + m[3] + "</small>" : "");
    });
    setHTML("pingsTitle", v.pingsTitle);
    v.pings.forEach(function (pg, i) { pingEls[i].innerHTML = "<small>" + pg[0] + "</small>" + pg[1]; });
    setHTML("replyText", v.reply); setHTML("ask", v.ask); setHTML("bar3", v.bar3); setHTML("rolesLine", v.rolesLine);
    setHTML("solveLabel", v.solveLabel); setHTML("solveTitle", v.solveTitle); setHTML("nextText", v.next);
    setHTML("sgrid", v.solve.map(function (s) { return '<article class="scard"><span class="shine"></span><p class="prob">' + s[0] + "</p><h3>" + s[1] + '</h3><p class="ans">' + s[2] + "</p></article>"; }).join(""));
    bindCards();
    var k = document.getElementById("kicker"); k.textContent = v.kicker; k.classList.remove("flash"); void k.offsetWidth; k.classList.add("flash");
    picker.querySelectorAll("button").forEach(function (b) { b.setAttribute("aria-pressed", b.dataset.who === key ? "true" : "false"); });
    if (fromTap || key !== "general") { chip.hidden = false; chip.innerHTML = '<span class="x">For: </span>' + v.chip + " ▾"; }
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
      apply(b.dataset.who, true);
      P.forEach(function (p) { p.a += (Math.random() - .5) * 3; p.s = Math.min(2.4, p.s + 1); });
      setTimeout(function () { P.forEach(function (p) { p.s = .25 + Math.random() * .8; }); }, 700);
    });
  });
  chip.addEventListener("click", function () {
    if (window.lenisRef) window.lenisRef.scrollTo(0); else window.scrollTo({ top: 0, behavior: "smooth" });
  });
  var start = "general";
  try { var saved = localStorage.getItem("saekhi-who"); if (saved && PERSONAS[saved]) start = saved; } catch (e) {}
  apply(start, false);
  storyAt(0);
  requestAnimationFrame(frame);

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
    document.querySelectorAll('a[href^="#"]').forEach(function (a) { a.addEventListener("click", function (e) { var id = a.getAttribute("href"); if (id.length > 1) { e.preventDefault(); lenis.scrollTo(id); } }); });
  }

  if (!still) gsap.from("#headline .ch", { yPercent: 100, opacity: 0, duration: 1.1, ease: "expo.out", stagger: 0.018, delay: 0.1 });
  ScrollTrigger.create({ trigger: "#storm", start: "top top", end: "bottom bottom", scrub: true, onUpdate: function (s) { storyAt(s.progress); } });

  var skews = document.querySelectorAll(".skew");
  ScrollTrigger.create({ onUpdate: function (s) { var v = Math.max(-6, Math.min(6, s.getVelocity() / 400)); skews.forEach(function (el) { el.style.transform = "skewX(" + (-v) + "deg)"; }); } });

  bindStatement();

  var track = document.getElementById("htrack");
  var slide = gsap.to(track, { x: function () { return -(track.scrollWidth - innerWidth); }, ease: "none",
    scrollTrigger: { trigger: "#week", pin: true, scrub: 1, start: "top top", end: function () { return "+=" + (track.scrollWidth - innerWidth); }, invalidateOnRefresh: true } });
  dayEls.forEach(function (day) {
    gsap.timeline({ scrollTrigger: { trigger: day, containerAnimation: slide, start: "left 62%", end: "left 30%", scrub: true } })
      .to(day.querySelector(".strike"), { scaleX: 1, duration: 0.4 })
      .to(day.querySelector(".what"), { opacity: 0.4, duration: 0.3 }, "<0.2")
      .to(day.querySelector(".stamp"), { opacity: 1, scale: 1, duration: 0.4, ease: "back.out(1.6)" })
      .to(day.querySelector(".did"), { opacity: 1, duration: 0.3 }, "<");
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
  var form = document.getElementById("wl"), note = document.getElementById("wlNote");
  if (!form) return;
  var store = { android: "the Play Store", iphone: "the App Store" };
  function say(text, kind) { note.textContent = text; note.className = "note" + (kind ? " " + kind : ""); }
  var back = new URLSearchParams(location.search).get("waitlist");
  if (back) {
    var n = Number(back);
    if (Number.isInteger(n) && n > 0) say("You're on the list, #" + n + ". We'll write once, when Saekhi is out.", "ok");
    else if (back === "email") say("That email doesn't look right. Try again?", "err");
    else say("The list couldn't be reached. Write to hello@saekhi.com and we'll add you.", "err");
  }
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
})();
