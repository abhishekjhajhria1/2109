// The four things Saekhi does, shown rather than told (1 Dec 2026, the owner:
// "Add animations and more elements so the landing page explain everything").
// Each scene is a small working picture of the app on the page's one material
// (a sugar block): things arriving and being caught, a day being planned, the
// day going sideways and the plan keeping up, a road and a card that comes
// back. Every behaviour shown is in the beta; the words follow the reader's
// kind of week (the bar's role switch). A scene plays when it is on screen,
// loops quietly while it stays, and stops when it leaves. Under Reduce Motion
// each shows its last frame, still.

var DAY0 = 9, DAY1 = 20;
var DATA = {
  general: {
    prob: ["Things arrive in a dozen apps", "A list isn't a day", "The day goes sideways", "No time to get better"],
    catch: [["WhatsApp", "Riya", "Dinner on Sunday", ["Sun", "8:00 pm"]], ["Screenshot", "Release plan", "Review moved to Thursday", ["Thu", "3:00 pm", "Room 4"]], ["Gmail", "Finance", "Invoice 4471 to approve", ["Fri", "Due"]]],
    fixed: [[9, 10, "Team sync"], [11.5, 13, "Design review"], [14, 15.5, "Quarterly review"]],
    tasks: [[10, 11, "Reply to Arjun"], [13, 14, "Numbers by EOD"], [16, 17, "Deck for the 6 pm"]],
    next: ["Reply to Arjun", "He has been waiting since Monday"],
    late: [2, 16.5], move: [2, 17], wait: 1, toast: ["Riya", "In a meeting till 4:30, will call you after."],
    road: ["Scale", "Caching", "Queues", "Storage", "Trade-offs", "Interview"], card: ["What does a cache trade away?", "Freshness, for speed."], roadName: "System design"
  },
  student: {
    prob: ["Notices arrive as photos in the class group", "Classes, labs and placements in one week", "The lab runs late and five messages wait", "Learned for the exam, gone by placements"],
    catch: [["WhatsApp", "Class group", "Mid-sem moved to Thursday", ["Thu", "9:00 am", "LT-2"]], ["Photo", "Notice board", "Internship form closes", ["Fri", "5:00 pm"]], ["Gmail", "Placement cell", "Aptitude test", ["Mon", "10:00 am"]]],
    fixed: [[9, 10, "Data structures"], [10, 11, "Operating systems"], [14, 16, "Physics lab"]],
    tasks: [[11.5, 12.5, "Assignment 3"], [16.5, 17.5, "Lab record"], [18.5, 19.5, "Revise graphs"]],
    next: ["Assignment 3", "Due tomorrow at 9 am"],
    late: [2, 17], move: [1, 17.5], wait: 2, toast: ["Mum", "In lab till 5, will call you after."],
    road: ["Arrays", "Hashing", "Trees", "Graphs", "DP", "Mock test"], card: ["When does BFS beat DFS?", "Shortest paths on unweighted graphs."], roadName: "SDE-1"
  },
  engineer: {
    prob: ["Release dates hide in screenshots", "Context switching, all day", "Pinged while you're in a review", "A new stack every quarter"],
    catch: [["Slack", "Team", "Release moved to Thursday", ["Thu", "4:00 pm"]], ["Screenshot", "Incident notes", "Postmortem due", ["Fri", "Due"]], ["Gmail", "Your lead", "1:1 moved", ["Wed", "12:00 pm"]]],
    fixed: [[9, 10, "Stand-up and planning"], [12, 13, "1:1 with your lead"], [14, 15.5, "Incident review"]],
    tasks: [[10, 11.5, "PR reviews"], [13, 14, "Design doc"], [16, 17, "Deploy 4.2"]],
    next: ["PR reviews", "Dev is blocked on you"],
    late: [2, 16.5], move: [2, 17], wait: 1, toast: ["Riya", "In a review till 4:30, will call you after."],
    road: ["Fallacies", "Consensus", "Raft", "Storage", "Queues", "Design"], card: ["What does Raft elect?", "A leader, by a majority vote."], roadName: "Distributed systems"
  },
  manager: {
    prob: ["Asks arrive in five apps", "Back-to-back from nine to six", "The QBR runs over", "No time to learn the business side"],
    catch: [["WhatsApp", "Leadership group", "Budget review moved", ["Fri", "11:00 am"]], ["Screenshot", "Board deck", "Numbers due", ["Thu", "Due"]], ["Gmail", "Arjun", "Can we move our 1:1?", ["Wed", "3:00 pm"]]],
    fixed: [[9, 10, "Leadership sync"], [11, 12, "1:1 with Priya"], [14, 15.5, "QBR"]],
    tasks: [[10, 11, "Approve leave"], [12, 13, "Reply to Finance"], [16, 17, "QBR follow-ups"]],
    next: ["Approve leave", "Two people are waiting"],
    late: [2, 16.5], move: [2, 17], wait: 1, toast: ["Riya", "In the QBR till 4:30, will call you after."],
    road: ["Pricing", "Positioning", "Channels", "Metrics", "Narrative", "Launch"], card: ["What is CAC payback?", "Months to earn back what a customer cost."], roadName: "Go to market"
  }
};

function esc(s) { return String(s).replace(/&/g, "&amp;").replace(/</g, "&lt;"); }
function top(h) { return ((h - DAY0) / (DAY1 - DAY0) * 100).toFixed(2) + "%"; }
function tall(a, b) { return ((b - a) / (DAY1 - DAY0) * 100).toFixed(2) + "%"; }
function clock(h) { var hh = Math.floor(h), m = Math.round((h - hh) * 60); return (hh > 12 ? hh - 12 : hh) + (m ? ":" + String(m).padStart(2, "0") : "") + (hh >= 12 ? " pm" : " am"); }

function dayHTML(d, withNext) {
  var hours = "";
  for (var h = DAY0 + 1; h < DAY1; h += 2) hours += '<span class="hr" style="top:' + top(h) + '">' + clock(h) + "</span>";
  var fixed = d.fixed.map(function (b, i) { return '<div class="blk fix" data-i="' + i + '" style="top:' + top(b[0]) + ";height:" + tall(b[0], b[1]) + '"><b>' + esc(b[2]) + "</b></div>"; }).join("");
  var tasks = d.tasks.map(function (b, i) { return '<div class="blk task" data-i="' + i + '" style="top:' + top(b[0]) + ";height:" + tall(b[0], b[1]) + '"><b>' + esc(b[2]) + "</b><small>" + clock(b[0]) + "</small></div>"; }).join("");
  return (withNext ? '<div class="nextc"><small>Do this next</small><b>' + esc(d.next[0]) + "</b><span>" + esc(d.next[1]) + "</span></div>" : "") +
    '<div class="cal">' + hours + fixed + tasks + '<i class="now" style="top:' + top(d.tasks[0][0]) + '"></i></div>';
}

var BUILD = {
  catch: function (d) {
    return '<div class="sc-catch"><div class="srcs">' + d.catch.map(function (c, i) { return '<span class="src" data-i="' + i + '"><b>' + esc(c[0]) + "</b>" + esc(c[1]) + "</span>"; }).join("") +
      '</div><ul class="kept">' + d.catch.map(function (c, i) { return '<li data-i="' + i + '"><b>' + esc(c[2]) + '</b><span class="chips">' + c[3].map(function (x) { return "<em>" + esc(x) + "</em>"; }).join("") + '</span><span class="ok">Kept</span></li>'; }).join("") + "</ul></div>";
  },
  plan: function (d) { return '<div class="sc-day plan">' + dayHTML(d, true) + "</div>"; },
  keep: function (d) {
    return '<div class="sc-day keep">' + dayHTML(d, false) +
      '<div class="toastc"><small>Sent for you to ' + esc(d.toast[0]) + ", once</small>" + esc(d.toast[1]) + "</div>" +
      '<div class="tmr"><small>Tomorrow</small><b>' + esc(d.tasks[d.wait][2]) + "</b></div></div>";
  },
  grow: function (d) {
    return '<div class="sc-grow"><p class="rname">' + esc(d.roadName) + '</p><ol class="road"><i class="line"><i class="fill"></i></i>' + d.road.map(function (n, i) { return '<li data-i="' + i + '"><i></i><span>' + esc(n) + "</span></li>"; }).join("") +
      '</ol><div class="duo"><div class="card"><div class="face f"><small>Comes back today</small><b>' + esc(d.card[0]) + '</b></div><div class="face b"><small>The answer</small><b>' + esc(d.card[1]) + "</b></div></div>" +
      '<figure class="curve"><svg viewBox="0 0 220 90" aria-hidden="true"><path class="decay" d="M8 14 C 40 14, 52 60, 78 66 L 78 18 C 104 18, 118 52, 142 58 L 142 22 C 168 22, 182 44, 212 48"/><circle class="dot" r="4.5" cx="78" cy="66"/></svg><figcaption>Each time it comes back just before you would forget, it stays longer.</figcaption></figure></div></div>';
  }
};

// The five smaller scenes: everything around the day (the same rules - only
// what the beta does, a frame at a time).
BUILD.read = function () {
  return '<div class="sc-read"><div class="shot"><i class="scan"></i><span class="ln" style="width:72%"></span><span class="ln hit" style="width:58%"></span><span class="ln" style="width:80%"></span><span class="ln hit" style="width:40%"></span><span class="ln" style="width:66%"></span></div>' +
    '<div class="facts"><em>Thu, 9:00 am</em><em>Room LT-2</em><em>Fee 1,200</em></div></div>';
};
BUILD.speak = function () {
  return '<div class="sc-speak"><div class="nt"><small>7:30 am, your morning brief</small><b>Three things today. The first is at 10.</b></div>' +
    '<div class="nt"><small>5:55 pm, a reminder</small><b>Send the deck</b><span class="nb"><u class="done">Done</u><u>Later</u></span></div>' +
    '<div class="nt"><small>9:00 pm, your evening</small><b>Four done. One moves to tomorrow.</b></div></div>';
};
BUILD.ask = function () {
  return '<div class="sc-ask"><p class="q">What did I note about base rates?</p><div class="a"><b>Start from how common a thing is, before the evidence.</b><small>From your note, “Thinking, chapter 14”</small></div>' +
    '<p class="q">Remind me to call Mum at 6</p><div class="a act"><b>Call Mum, today at 6:00 pm</b><span class="keep">Keep</span></div></div>';
};
BUILD.life = function () {
  return '<div class="sc-life"><div class="tile spend"><small>You said</small><b>“spent 120 on lunch”</b><span class="tot">This week <strong>1,720</strong></span></div>' +
    '<div class="tile water"><small>Water</small><span class="cups">' + "<i></i>".repeat(8) + '</span><b class="wn">3 of 8</b></div>' +
    '<div class="tile gym"><small>From your watch</small><b>Gym, 52 min</b><span class="tick">Counted toward your plan</span></div></div>';
};
BUILD.yours = function () {
  return '<div class="sc-yours"><ul class="sigs"><li><span>Sleep</span><i></i></li><li><span>Steps</span><i></i></li><li><span>Your calendar\'s busy times</span><i></i></li><li><span>Messages while you\'re busy</span><i></i></li></ul>' +
    '<p class="line"><b>Each one off until you say.</b> On your phone, offline, with no account.</p></div>';
};

// One timeline per scene: [ms, step]. step(el) adds the state for that moment.
function $(el, sel) { return Array.prototype.slice.call(el.querySelectorAll(sel)); }
var PLAY = {
  catch: function (el) {
    var steps = [];
    [0, 1, 2].forEach(function (i) {
      var t = 300 + i * 2300;
      steps.push([t, function () { el.querySelector('.src[data-i="' + i + '"]').classList.add("in"); }]);
      steps.push([t + 800, function () { el.querySelector('.src[data-i="' + i + '"]').classList.add("out"); el.querySelector('.kept li[data-i="' + i + '"]').classList.add("in"); }]);
      steps.push([t + 1250, function () { $(el, '.kept li[data-i="' + i + '"] em').forEach(function (e, k) { setTimeout(function () { e.classList.add("lit"); }, k * 160); }); }]);
      steps.push([t + 1900, function () { el.querySelector('.kept li[data-i="' + i + '"] .ok').classList.add("on"); }]);
    });
    return { steps: steps, length: 9600 };
  },
  plan: function (el) {
    var steps = [];
    $(el, ".fix").forEach(function (b, i) { steps.push([300 + i * 260, function () { b.classList.add("in"); }]); });
    $(el, ".task").forEach(function (b, i) { steps.push([1500 + i * 600, function () { b.classList.add("in"); }]); });
    steps.push([3600, function () { el.querySelector(".now").classList.add("in"); el.querySelector(".nextc").classList.add("in"); }]);
    return { steps: steps, length: 8200 };
  },
  keep: function (el, d) {
    var steps = [];
    steps.push([0, function () { $(el, ".blk").forEach(function (b) { b.classList.add("in"); }); }]);
    steps.push([1200, function () { var b = el.querySelector('.fix[data-i="' + d.late[0] + '"]'), f = d.fixed[d.late[0]]; b.style.height = tall(f[0], d.late[1]); b.classList.add("late"); }]);
    steps.push([1900, function () { var b = el.querySelector('.task[data-i="' + d.move[0] + '"]'), t = d.tasks[d.move[0]]; b.style.top = top(d.move[1]); b.querySelector("small").textContent = clock(d.move[1]); b.classList.add("moved"); }]);
    steps.push([2800, function () { el.querySelector(".toastc").classList.add("in"); }]);
    steps.push([4600, function () { el.querySelector('.task[data-i="' + d.wait + '"]').classList.add("wait"); }]);
    steps.push([5400, function () { el.querySelector('.task[data-i="' + d.wait + '"]').classList.add("gone"); el.querySelector(".tmr").classList.add("in"); }]);
    return { steps: steps, length: 10000 };
  },
  grow: function (el) {
    var steps = [];
    $(el, ".road li").forEach(function (n, i) { steps.push([300 + i * 520, function () { n.classList.add("lit"); el.querySelector(".fill").style.width = (i / 5 * 100) + "%"; }]); });
    steps.push([3600, function () { el.querySelector(".curve").classList.add("in"); }]);
    steps.push([4600, function () { el.querySelector(".card").classList.add("flip"); }]);
    return { steps: steps, length: 9200 };
  }
};

PLAY.read = function (el) {
  return { length: 7200, steps: [[300, function () { el.querySelector(".shot").classList.add("run"); }],
    [1700, function () { $(el, ".ln.hit").forEach(function (l) { l.classList.add("lit"); }); }]].concat($(el, ".facts em").map(function (e, i) { return [2100 + i * 320, function () { e.classList.add("in"); }]; })) };
};
PLAY.speak = function (el) {
  var n = $(el, ".nt");
  return { length: 7800, steps: [[300, function () { n[0].classList.add("in"); }], [1500, function () { n[1].classList.add("in"); }], [2500, function () { el.querySelector(".done").classList.add("tap"); }], [3000, function () { n[1].classList.add("did"); }], [3700, function () { n[2].classList.add("in"); }]] };
};
PLAY.ask = function (el) {
  var q = $(el, ".q"), a = $(el, ".a");
  return { length: 9000, steps: [[300, function () { q[0].classList.add("in"); }], [1000, function () { a[0].classList.add("in"); }], [3000, function () { q[1].classList.add("in"); }], [3700, function () { a[1].classList.add("in"); }], [5000, function () { el.querySelector(".keep").classList.add("tap"); }]] };
};
PLAY.life = function (el) {
  var cups = $(el, ".cups i");
  var steps = [[300, function () { $(el, ".tile").forEach(function (t, i) { setTimeout(function () { t.classList.add("in"); }, i * 220); }); cups.slice(0, 3).forEach(function (c) { c.classList.add("full"); }); }],
    [1300, function () { var t = el.querySelector(".tot strong"); t.textContent = "1,840"; t.classList.add("bump"); }]];
  [3, 4, 5].forEach(function (k, i) { steps.push([2100 + i * 420, function () { cups[k].classList.add("full"); el.querySelector(".wn").textContent = (k + 1) + " of 8"; }]); });
  steps.push([3700, function () { el.querySelector(".gym").classList.add("ok"); }]);
  return { length: 7800, steps: steps };
};
PLAY.yours = function (el) {
  var li = $(el, ".sigs li");
  return { length: 7400, steps: [[300, function () { li.forEach(function (l, i) { setTimeout(function () { l.classList.add("in"); }, i * 140); }); }], [1700, function () { li[2].classList.add("tap"); }], [2000, function () { li[2].classList.add("on"); }], [2600, function () { el.querySelector(".line").classList.add("in"); }]] };
};

export function mountScenes(root) {
  var still = matchMedia("(prefers-reduced-motion: reduce)").matches;
  var stages = Array.prototype.slice.call(root.querySelectorAll("[data-scene]"));
  var role = "general", runs = new Map();
  function draw(stage) { var k = stage.getAttribute("data-scene"); stage.innerHTML = BUILD[k](DATA[role] || DATA.general); }
  function stop(stage) { var r = runs.get(stage); if (r) { r.timers.forEach(clearTimeout); runs.delete(stage); } }
  function play(stage) {
    stop(stage); draw(stage);
    var k = stage.getAttribute("data-scene"), d = DATA[role] || DATA.general, tl = PLAY[k](stage, d), r = { timers: [] };
    if (still) { tl.steps.forEach(function (s) { s[1](); }); stage.classList.add("still"); return; }
    tl.steps.forEach(function (s) { r.timers.push(setTimeout(s[1], s[0])); });
    r.timers.push(setTimeout(function () { stage.classList.add("fade"); }, tl.length - 500));
    r.timers.push(setTimeout(function () { stage.classList.remove("fade"); if (runs.get(stage) === r) play(stage); }, tl.length));
    runs.set(stage, r);
  }
  var seen = new Set();
  var io = new IntersectionObserver(function (es) {
    es.forEach(function (e) {
      if (e.isIntersecting) { seen.add(e.target); play(e.target); }
      else { seen.delete(e.target); stop(e.target); }
    });
  }, { threshold: 0.35 });
  stages.forEach(function (s) { draw(s); io.observe(s); });
  // the problems above each scene follow the role too
  function captions() { var d = DATA[role] || DATA.general; Array.prototype.slice.call(root.querySelectorAll("[data-prob]")).forEach(function (p) { p.textContent = d.prob[+p.getAttribute("data-prob")]; }); }
  captions();
  return {
    setRole: function (r) { role = DATA[r] ? r : "general"; captions(); stages.forEach(function (s) { if (seen.has(s)) play(s); else draw(s); }); }
  };
}
