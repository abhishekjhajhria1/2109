// saekhi.com/work: the sky page, plus the two things a reader can do there -
// tick what happened in their week, and show the roadmaps for their role.
import { skyPage } from "./sky-page.js";

skyPage();

// Tick what happened to you: each tick shows what Saekhi does about it.
(function () {
  var list = document.getElementById("slips"), nEl = document.getElementById("tickN"), line = document.getElementById("tickLine");
  if (!list) return;
  var total = list.querySelectorAll("button[data-id]").length;
  list.addEventListener("click", function (e) {
    var b = e.target.closest("button[data-id]"); if (!b) return;
    b.setAttribute("aria-pressed", b.getAttribute("aria-pressed") === "true" ? "false" : "true");
    var n = list.querySelectorAll('button[aria-pressed="true"]').length;
    nEl.textContent = n;
    line.textContent = n === 0 ? "Nothing ticked yet." : n === 1 ? "One this week. Saekhi already handles it." : n + " this week, and Saekhi already handles every one of them.";
    nEl.parentNode.classList.toggle("on", n > 0);
  });
  nEl.parentNode.querySelector("span").textContent = "/" + total;
})();

// Roadmaps for: all, engineers, managers. A shelf with nothing left is hidden.
(function () {
  var who = document.getElementById("who2"), shelves = document.getElementById("shelves");
  if (!who) return;
  who.addEventListener("click", function (e) {
    var b = e.target.closest("button[data-who]"); if (!b) return;
    var w = b.getAttribute("data-who");
    who.querySelectorAll("button").forEach(function (x) { x.setAttribute("aria-pressed", x === b ? "true" : "false"); });
    shelves.querySelectorAll(".shelf").forEach(function (s) {
      var shown = 0;
      s.querySelectorAll("li").forEach(function (li) {
        var keep = w === "all" || li.hasAttribute(w === "eng" ? "data-eng" : "data-mgr");
        li.hidden = !keep; if (keep) shown++;
      });
      s.hidden = shown === 0;
      var n = s.querySelector(".sh h3 span"); if (n) n.textContent = shown;
    });
  });
  // on a phone a shelf shows its first four; the rest are a tap away
  shelves.addEventListener("click", function (e) {
    var b = e.target.closest(".morebtn"); if (!b) return;
    var s = b.closest(".shelf"), open = s.classList.toggle("open");
    if (!b.dataset.label) b.dataset.label = b.textContent;
    b.textContent = open ? "Fewer" : b.dataset.label;
  });
})();
