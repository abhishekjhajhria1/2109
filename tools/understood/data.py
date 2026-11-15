"""Training sentences for the phone's small model (ADR-0180).

Each line is one thing a reader might type into Ask, and the one call it
means: {"said", "call", "args", "lang"}. Run:

    python tools/understood/data.py > train.jsonl

Deterministic: the same seed writes the same file, so a model can be traced
to the data it learned from. No reader's words are in it - every sentence is
made here from templates and the slot lists below (AGENTS.md rule 4: nothing a
reader writes is used without their yes, and training data would need its own
consent op and ADR).

The test set (`test.jsonl`) is written by hand, separately, in phrasings these
templates do not use, so a score on it says how the model does on words it has
not seen.
"""

import json
import random
import sys

SEED = 20261115
rng = random.Random(SEED)

# ---------------------------------------------------------------- slots

TASKS = [
    "lab report", "chem lab", "DSA assignment", "physics assignment", "maths homework",
    "fee payment", "hostel fees", "library books", "project report", "resume",
    "LinkedIn profile", "OS notes", "DBMS project", "economics essay", "groceries",
    "laundry", "bank KYC", "internship application", "SOP draft", "mock test",
    "aptitude practice", "seminar slides", "tutorial sheet", "electricity bill",
    "phone recharge", "passport renewal", "room cleaning", "mess bill", "assignment 3",
    "lab record", "viva prep", "unit test revision", "thesis chapter", "presentation",
    "group project", "mid-sem notes", "blog post", "portfolio", "leetcode daily",
    "workshop registration", "scholarship form", "exam form", "certificate upload",
    "medical certificate", "bike service", "birthday gift", "parcel pickup",
    "book return", "notes printout", "file submission", "case study", "reading list",
    "cover letter", "research paper", "quiz prep", "practical file", "eco assignment",
    "CN lab", "ML project", "stats homework", "accounts worksheet", "hindi essay",
]

COURSES = [
    "Physics", "Chemistry", "Maths", "Biology", "DSA", "Operating Systems", "DBMS",
    "Computer Networks", "Economics", "Accounts", "English", "History",
    "Political Science", "Thermodynamics", "Signals and Systems", "Digital Electronics",
    "Machine Learning", "Statistics", "Organic Chemistry", "Anatomy", "Physiology",
    "Biochemistry", "Microeconomics", "Business Law", "Marketing", "Discrete Maths",
    "Compiler Design", "Mechanics", "OS", "CN", "chem", "bio", "phy", "eco", "maths",
]

# Instruments are played; the rest are practised or worked on.
PLAYED = ["guitar", "piano", "violin", "keyboard", "flute", "tabla", "ukulele", "drums"]
WORKED = [
    "coding", "drawing", "singing", "French", "German", "Spanish", "Japanese", "chess",
    "dancing", "typing", "public speaking", "writing", "photography", "sketching",
    "calligraphy", "video editing", "painting", "DSA problems", "Korean", "beatboxing",
]
SKILLS = PLAYED + WORKED

# (as typed in English, as a when the core reads)
WHEN_EN = [
    ("tomorrow", "tomorrow"),
    ("tomorrow at 6 pm", "tomorrow at 6 pm"),
    ("tomorrow at 9 am", "tomorrow at 9 am"),
    ("tomorrow evening at 7", "tomorrow at 7 pm"),
    ("tonight", "tonight"),
    ("tonight at 9", "tonight at 9 pm"),
    ("at 5 pm", "at 5 pm"),
    ("at 8 pm", "at 8 pm"),
    ("6pm", "at 6 pm"),
    ("on Friday", "on Friday"),
    ("Friday at 5 pm", "Friday at 5 pm"),
    ("on Monday", "on Monday"),
    ("Monday at 10 am", "Monday at 10 am"),
    ("Saturday", "on Saturday"),
    ("on Sunday evening at 6", "Sunday at 6 pm"),
    ("Wednesday", "on Wednesday"),
    ("Thursday at 4", "Thursday at 4 pm"),
    ("next Tuesday", "next Tuesday"),
]

# (as typed in Hinglish, as a when the core reads)
WHEN_HI = [
    ("kal", "tomorrow"),
    ("kal shaam 6 baje", "tomorrow at 6 pm"),
    ("kal subah 9 baje", "tomorrow at 9 am"),
    ("kal 7 baje", "tomorrow at 7 pm"),
    ("aaj raat", "tonight"),
    ("aaj raat 9 baje", "tonight at 9 pm"),
    ("shaam 5 baje", "at 5 pm"),
    ("raat 8 baje", "at 8 pm"),
    ("Friday ko", "on Friday"),
    ("Friday ko 5 baje", "Friday at 5 pm"),
    ("Monday ko", "on Monday"),
    ("Saturday ko", "on Saturday"),
    ("Sunday shaam 6 baje", "Sunday at 6 pm"),
    ("Wednesday ko", "on Wednesday"),
]

REMIND_EN = [
    "call mom", "pay the hostel fee", "submit the assignment", "buy milk",
    "book the train ticket", "renew my bus pass", "take my medicine", "email Prof Sharma",
    "water the plants", "charge my laptop", "pick up the laundry", "revise chapter 4",
    "send the report to Riya", "print the admit card", "wish Aman happy birthday",
    "return the library book", "fill the scholarship form", "check the placement portal",
    "drink water", "message the group about the project",
]
REMIND_HI = [
    "mummy ko call karna", "fees bharni", "assignment submit karna", "doodh lana",
    "train ticket book karna", "dawai leni", "laundry uthani", "Riya ko report bhejni",
    "admit card print karna", "papa ko call karna", "notes photocopy karwane",
    "bus pass renew karna", "recharge karna",
]

SPEND_ON = [
    "lunch", "dinner", "chai", "coffee", "auto", "a cab", "metro card", "books",
    "printouts", "a movie", "recharge", "groceries", "snacks", "shoes", "mess fees",
    "xerox", "stationery", "a haircut", "a Swiggy order", "a Zomato order",
    "gym membership", "notes", "a pen drive", "maggi",
]
AMOUNTS = ["20", "30", "45", "50", "60", "80", "99", "120", "150", "200", "250", "300",
           "349", "400", "450", "500", "750", "999", "1200", "1500", "2k", "1.5k", "3000"]

# ---------------------------------------------------------------- more slots
# Round two (15 Nov 2026): the first model spelled names it had seen ("Calculs",
# "Sociochemistry") instead of copying them. More names, many made up, teach
# it to copy the words it is given rather than recall a list.

SUBJECTS = [
    "physics", "chem", "bio", "DSA", "OS", "maths", "economics", "history", "english",
    "accounts", "stats", "marketing", "anatomy", "law", "design", "architecture", "civil",
    "mech", "EEE", "pharma", "sociology", "psychology", "geography", "zoology", "botany",
    "finance", "philosophy", "genetics", "calculus", "networks", "compiler", "AI", "web dev",
    "cloud", "nursing", "microbio", "polity", "hindi", "french", "commerce",
]
ARTIFACTS = [
    "assignment", "lab report", "notes", "project", "essay", "worksheet", "quiz prep",
    "presentation", "slides", "record", "file", "case study", "revision", "homework",
    "report", "summary", "draft", "practical", "viva prep", "mind map",
    "flashcards", "question bank", "journal", "portfolio", "mock test",
]
LIFE_TASKS = [
    "fee payment", "bank KYC", "rent transfer", "laundry", "groceries",
    "parcel pickup", "haircut", "passport photos",
"room cleaning", "electricity bill", "phone bill", "bus pass",
    "doctor visit", "insurance form", "PAN card update", "aadhaar update", "cab booking",
    "club meeting", "fest registration", "scholarship renewal", "hostel form", "bike repair", "shoe repair",
    "gift shopping", "trip planning", "ticket booking", "resume update",
    "cover letter", "LinkedIn post", "portfolio site", "GitHub cleanup", "email to HOD",
]
REAL_COURSES = [
"Botany", "Calculus", "Sociology",
    "Psychology", "Linear Algebra", "Data Structures", "Microbiology", "Immunology",
    "Pathology", "Constitutional Law", "Contract Law", "Macroeconomics", "Econometrics",
    "Cost Accounting", "Auditing", "Taxation", "Operations Research", "Supply Chain",
    "Human Resources", "Organisational Behaviour", "Strength of Materials",
    "Surveying", "Structural Analysis", "Power Systems", "Control Systems",
    "Electromagnetics", "VLSI Design", "Embedded Systems", "Cryptography",
    "Software Engineering", "Theory of Computation", "Probability", "Real Analysis",
    "Abstract Algebra", "Quantum Mechanics", "Optics", "Inorganic Chemistry",
    "Physical Chemistry", "Ecology", "Environmental Science", "Indian History",
    "World History", "Public Administration", "International Relations", "Journalism",
    "Film Studies", "Graphic Design", "Fashion Design", "Interior Design", "Urban Planning",
    "Nursing Fundamentals", "Community Medicine", "Forensic Medicine", "Dental Anatomy",
    "Pharmaceutics", "Hospital Management", "Hotel Management", "Mass Communication",
]
INSTRUMENTS_MORE = ["harmonium", "sitar", "cello", "mridangam", "bass guitar"]
SKILLS_MORE = [
"knitting", "coding interviews", "debating",
    "stand-up comedy", "poetry", "baking", "cooking", "Rubik's cube", "magic tricks",
    "skateboarding", "digital art", "3D modelling", "animation", "Arabic", "Italian",
    "Tamil", "Bengali", "sign language", "meditation", "journaling", "speed reading",
    "touch typing", "music production", "beat making", "UI design", "sketchnoting",
]
SPEND_MORE = [
"momos", "a thali", "the canteen",
    "an Uber", "a Rapido", "a haircut", "laundry", "rent", "a gift", "a cake", "biryani",
    "a pizza", "chocolates", "medicines", "a charger", "a notebook", "pens", "a phone case",
    "the mess", "juice", "ice cream", "a book", "a course", "a concert ticket", "data pack",
    "kitaabein", "dawai", "kapde", "chappal", "nashta",
]
REMIND_VERBS = ["call", "email", "message", "meet", "pay", "submit", "book", "buy",
                "return", "renew", "collect", "print", "send", "check", "fill"]
REMIND_OBJECTS = ["Riya", "the warden", "Prof Mehta", "the bank", "the landlord",
                  "the form", "the lab slot", "a cake", "the charger", "the library card",
                  "the parcel", "the admit card", "the report", "the portal", "the fee"]
REMIND_HI_MORE = ["didi ko call karna", "bijli ka bill bharna",
                  "kapde dhone", "sabzi lani", "bhaiya ko message karna", "form bharna",
                  "lab slot book karna", "dost ko paise lautane", "dawai lani"]

SYLLABLES = ["ka", "ri", "vo", "zen", "tar", "mo", "lu", "pex", "dra", "qui", "nor", "bel",
             "sa", "vi", "ton", "rak", "mi", "lo", "fen", "gor", "ush", "tel", "wa", "yon"]


def made_up(rng, capital=True):
    """A word nobody has seen, so the model must copy it rather than recall it."""
    w = "".join(rng.choice(SYLLABLES) for _ in range(rng.choice([2, 3])))
    return w.capitalize() if capital else w


def a_task(rng):
    r = rng.random()
    if r < 0.40:
        return f"{rng.choice(SUBJECTS)} {rng.choice(ARTIFACTS)}"
    if r < 0.70:
        return rng.choice(LIFE_TASKS)
    if r < 0.85:
        return rng.choice(TASKS)
    return f"{made_up(rng)} {rng.choice(ARTIFACTS)}"


def a_course(rng):
    r = rng.random()
    if r < 0.55:
        return rng.choice(REAL_COURSES)
    if r < 0.80:
        return rng.choice(COURSES)
    if r < 0.90:
        return f"{made_up(rng)} Studies"
    return made_up(rng)


def a_skill(rng):
    r = rng.random()
    if r < 0.85:
        return rng.choice(SKILLS + INSTRUMENTS_MORE + SKILLS_MORE)
    return made_up(rng, capital=False)


def a_thing(rng):
    return rng.choice(SPEND_ON + SPEND_MORE)


def a_reminder(rng, lang):
    if lang == "hi":
        return rng.choice(REMIND_HI + REMIND_HI_MORE)
    if rng.random() < 0.5:
        return rng.choice(REMIND_EN)
    return f"{rng.choice(REMIND_VERBS)} {rng.choice(REMIND_OBJECTS)}"


# ---------------------------------------------------------------- templates
# {t} task, {c} course, {s} skill, {m} minutes, {w} when, {a} amount, {x} thing,
# {r} what to remember, {n} glasses.

DONE_EN = [
    "finally wrapped up the {t}", "{t} is done", "I'm through with the {t}",
    "uploaded the {t}", "sent off the {t}", "got my {t} done today", "{t}: finished", "{t} done", "got the {t} out of the way",
    "submitted the {t}", "finished {t}", "completed my {t}", "just finished the {t}",
    "{t}, done and dusted", "knocked out the {t}", "{t} sorted", "{t} submitted finally",
    "the {t} is finished", "wrapped up {t}", "managed to finish the {t}",
    "ticked off the {t}", "{t} is off my plate", "got the {t} done", "{t} complete",
    "the {t} is taken care of", "nailed the {t}", "{t} is finally over",
    "handed in the {t}", "just submitted my {t}", "mark {t} as done",
]
DONE_HI = [
    "{t} ho gaya", "{t} khatam", "{t} kar liya", "{t} submit kar diya",
    "{t} ho gaya finally", "aaj {t} kar diya", "{t} complete ho gaya", "maine {t} kar liya",
    "{t} khatam kar diya yaar", "{t} wala kaam ho gaya", "{t} nipta diya",
    "{t} done kar diya", "{t} bhar di", "{t} poora ho gaya",
    "aakhir {t} ho gaya", "{t} bhej diya", "{t} upload kar diya", "{t} khatam ho gayi",
]
DROP_EN = [
    "forget about the {t}", "I don't need to do the {t} anymore", "{t} is cancelled",
    "scrap the {t}", "no need for the {t} now", "get rid of {t}",
    "{t} isn't happening, remove it", "strike {t} off the list", "nix the {t}",
    "drop {t} from my list", "the {t} got cancelled", "never mind the {t}",
    "take the {t} off", "{t} is not needed anymore", "cross out {t}, not doing it",
"no longer doing the {t}", "toss the {t} from my to-dos",
    "they called off the {t}, delete it",
]
DROP_HI = [
    "{t} hata do", "{t} cancel ho gaya", "{t} ki zarurat nahi", "{t} list se hatao",
    "{t} nahi karna ab", "{t} rehne do", "{t} cancel kar do", "{t} ko list se nikaal do",
"{t} ki ab zarurat nahi hai", "{t} hata de list se",
    "{t} ab cancel hai",
]
MOVE_EN = [
    "do the {t} {w} instead", "can't do the {t} now, {w}", "{t} will have to wait till {w}",
    "let's do the {t} {w}", "I'll get to the {t} {w}", "put the {t} on {w}",
    "bump the {t} to {w}", "{t} later, {w}", "move my {t} over to {w}",
    "push back the {t} to {w}", "reschedule the {t}, {w} works", "do {t} {w}",
"the {t} goes to {w}",
    "slide the {t} to {w}", "the {t} can wait until {w}", "I'll handle the {t} {w}",
    "{t} {w} instead of now", "shift the {t} to {w}", "plan the {t} for {w}",
]
MOVE_HI = [
    "{t} {w} karunga", "{t} {w} karte hai", "{t} abhi nahi, {w}", "{t} {w} kar lenge",
    "{t} ko {w} shift karo", "{t} {w} pe daal do", "{t} {w} kar dunga",
"{t} {w} pe rakh do",
]
ATTENDED_EN = [
    "went to {c} today", "was in {c} class", "sat through {c}", "made it to {c}",
    "I was there for {c}", "showed up for {c}", "didn't miss {c} today",
    "{c} lecture attended", "went for the {c} lecture", "was present in {c}",
    "attended the {c} class", "made it to the {c} lecture on time",
"I did go to {c}",
    "was at the {c} lecture", "sat in the front row for {c} today",
]
ATTENDED_HI = [
    "{c} class attend kiya", "aaj {c} gaya tha", "{c} ki class mein tha",
    "{c} lecture attend kar liya", "{c} ki class ki aaj", "aaj {c} mein present tha",
"{c} lecture mein baitha tha",
    "aaj {c} ki class li",
]
MISSED_EN = [
    "couldn't make it to {c}", "skipped {c} today", "didn't go to {c}",
    "missed the {c} lecture", "slept through {c}", "{c} class missed",
    "wasn't in {c} today", "no {c} for me today", "bunked {c} again",
    "I wasn't at {c}", "didn't attend {c}", "had to skip the {c} class",
"overslept and missed {c}", "gave {c} a miss today",
    "I was absent for {c}", "couldn't attend {c}, was sick", "never went to {c} today",
]
MISSED_HI = [
    "aaj {c} nahi gaya", "{c} bunk kar diya", "{c} miss ho gaya", "{c} ki class chhut gayi",
    "{c} nahi ja paya", "aaj {c} ki class nahi ki", "{c} skip kar diya",
    "aaj {c} wali class chhod di", "{c} ka lecture miss kar diya", "{c} mein nahi gaya aaj",
"{c} mein absent tha",
]
GYM_DONE = [
    ("hit the gym", "en"), ("leg day done", "en"), ("did my workout", "en"),
    ("back from the gym", "en"), ("worked out this morning", "en"),
    ("finished my run", "en"), ("completed today's workout", "en"),
    ("just got back from a run", "en"), ("crushed my workout", "en"),
    ("chest and triceps done", "en"), ("gym session done", "en"),
    ("did 45 minutes of cardio", "en"), ("went for a 5k run", "en"),
    ("got my workout in", "en"), ("finished the gym", "en"), ("pull day done", "en"),
    ("gym ho gaya", "hi"), ("workout kar liya", "hi"), ("aaj gym gaya tha", "hi"),
    ("exercise ho gayi", "hi"), ("gym karke aaya", "hi"), ("aaj workout ho gaya", "hi"),
    ("run kar liya", "hi"), ("gym se aa gaya", "hi"),
    ("squats done", "en"), ("swam 20 laps", "en"), ("did yoga this morning", "en"),
    ("evening run complete", "en"), ("cycled 10 km", "en"), ("abs workout finished", "en"),
("subah daud ke aaya", "hi"), ("yoga kar liya", "hi"),
    ("workout khatam", "hi"), ("gym ho gaya bhai", "hi"),
]
GYM_SKIPPED = [
    ("not going to the gym today", "en"), ("skipping workout, too tired", "en"),
    ("no workout today", "en"), ("taking a rest day today", "en"),
    ("can't make it to the gym", "en"), ("knee hurts, skipping gym", "en"),
    ("no gym for me today", "en"), ("I'll skip the workout today", "en"),
    ("too sore to work out today", "en"), ("gym is a no today", "en"),
    ("giving the gym a miss today", "en"), ("not working out today", "en"),
    ("gym nahi jaunga aaj", "hi"), ("aaj workout skip", "hi"),
    ("body pain hai, gym nahi", "hi"), ("aaj exercise nahi hogi", "hi"),
    ("aaj gym off", "hi"), ("gym nahi ja raha aaj", "hi"), ("aaj workout nahi karunga", "hi"),
("no run today, it's raining", "en"),
    ("workout's off for today", "en"), ("calling off the gym today", "en"),
    ("feeling sick, no exercise today", "en"), ("aaj gym ki chhutti", "hi"),
("thakaan hai, workout nahi hoga", "hi"),
    ("aaj exercise se chhutti", "hi"), ("barish hai, run nahi", "hi"),
]
PRACTISED_EN_MIN = [
    "played {s} for {m} minutes", "did {m} min of {s}", "{s} practice for {m} mins",
    "{m} minutes of {s} today", "worked on {s} for {m} minutes",
    "{s} session done, {m} minutes", "got {m} mins of {s} in", "put in {m} minutes on {s}",
    "{m} min {s} practice", "practised {s} for {m} minutes",
]
PRACTISED_EN_HOUR = [
    ("worked on my {s} for an hour", "60"), ("an hour of {s} today", "60"),
    ("did half an hour of {s}", "30"), ("spent two hours on {s}", "120"),
    ("played {s} for an hour", "60"), ("{s} for half an hour", "30"),
]
PRACTISED_EN_BARE = [
    "practised {s} today", "got some {s} in", "did my {s} practice",
    "{s} practice done", "worked on my {s} a bit", "had a {s} session",
]
PRACTISED_HI_MIN = [
    "{m} minute {s} practice kiya", "aaj {s} {m} minute kiya", "{s} {m} min practice ho gayi",
    "{m} minute {s} kiya",
]
PRACTISED_HI_HOUR = [
    ("ek ghanta {s} kiya", "60"), ("aadha ghanta {s} practice kiya", "30"),
    ("do ghante {s} kiya", "120"),
]
PRACTISED_HI_BARE = ["{s} practice ho gayi", "aaj {s} practice kiya", "{s} ki practice kar li"]
SPENT_EN = [
    "{a} on {x}", "paid {a} for {x}", "{x} cost me {a}", "dropped {a} on {x}",
    "blew {a} on {x}", "{x} was {a}", "shelled out {a} for {x}", "rs {a} for {x}",
    "spent rs {a} on {x}", "{x} for {a}", "gave {a} for {x}", "₹{a} on {x}",
    "{x} set me back {a}", "{a} went on {x}", "bought {x} for {a}", "{x} came to {a}",
]
SPENT_HI = [
    "{x} pe {a} kharch kiye", "{x} mein {a} gaye", "{a} ka {x} liya", "{x} ke {a} diye",
    "{x} pe {a} lag gaye", "{a} rupaye {x} pe", "{x} mein {a} lage",
    "{x} pe {a} udaa diye", "{x} ke liye {a} diye",
]
WATER_EN = [
    ("had {n} glasses of water", None), ("{n} glasses of water so far", None),
    ("finished my water bottle", "2"), ("had some water", "1"),
    ("downed a glass of water", "1"), ("drank a bottle of water", "2"),
    ("had {n} glasses of water today", None), ("chugged {n} glasses of water", None),
("emptied my water bottle", "2"),
]
WATER_HI = [
    ("{n} glass paani piya", None), ("paani pi liya", "1"), ("{n} gilaas paani piya", None),
    ("ek bottle paani pi li", "2"), ("ek glass paani piya", "1"), ("do glass paani pee liya", "2"),
    ("char glass paani ho gaya", "4"), ("{n} glass paani ho gaya", None),
]
MEALS_EN = [
    ("grabbed lunch", "lunch", True), ("ate dinner at the mess", "dinner", True),
    ("finished breakfast", "breakfast", True), ("skipped lunch, no time", "lunch", False),
    ("didn't eat breakfast", "breakfast", False), ("no dinner tonight", "dinner", False),
    ("had a quick breakfast", "breakfast", True), ("lunch done", "lunch", True),
    ("missed dinner", "dinner", False), ("dinner done at the canteen", "dinner", True),
    ("forgot to eat lunch", "lunch", False), ("ate breakfast in the hostel", "breakfast", True),
    ("had poha for breakfast", "breakfast", True), ("lunch got skipped because of the lab", "lunch", False),
("ate dinner with friends", "dinner", True),
]
MEALS_HI = [
    ("nashta kar liya", "breakfast", True), ("lunch kar liya", "lunch", True),
    ("aaj breakfast nahi kiya", "breakfast", False), ("dinner skip kar diya", "dinner", False),
    ("raat ka khana kha liya", "dinner", True), ("lunch nahi kiya aaj", "lunch", False),
    ("dinner kar liya", "dinner", True), ("nashta nahi kiya", "breakfast", False),
    ("subah ka nashta ho gaya", "breakfast", True), ("raat ka khana nahi khaya", "dinner", False),
    ("lunch mein rajma chawal khaye", "lunch", True), ("dinner chhod diya aaj", "dinner", False),
]
REMIND_TEMPLATES_EN = [
    "don't let me forget to {r} {w}", "ping me {w} to {r}", "make sure I {r} {w}",
    "nudge me to {r} {w}", "set a reminder to {r} {w}", "{w} I have to {r}, remind me",
    "I must {r} {w}", "can you remind me to {r} {w}", "need a reminder to {r} {w}",
    "alert me {w} to {r}", "help me remember to {r} {w}",
"flag it for me {w}: {r}", "give me a heads up {w} to {r}",
    "tell me {w} to {r}",
]
REMIND_TEMPLATES_HI = [
    "{w} {r} yaad dilana", "{w} {r} hai, yaad dila dena", "mujhe {w} {r} yaad dilana",
    "{r} {w}, bhool na jaun", "{w} {r} ka reminder laga do", "{w} {r} hai, yaad dilana",
    "{r} hai {w}, reminder laga do", "{w} yaad dila dena {r}",
]

# ask_day: (sentence, topic, extra args) - extras use {c} {s} {w-day}
ASK = [
    ("what should I be doing right now", "next", {}), ("what's coming up", "next", {}),
    ("anything next?", "next", {}), ("what now", "next", {}),
    ("ab kya karna hai", "next", {}), ("aage kya hai", "next", {}),
    ("how's my day looking", "today", {}), ("what's the plan for today", "today", {}),
    ("what does today look like", "today", {}), ("aaj kya kya hai", "today", {}),
    ("aaj ka plan kya hai", "today", {}), ("give me today's rundown", "today", {}),
    ("what's on for tomorrow", "day", {"day": "tomorrow"}), ("kal kya hai", "day", {"day": "tomorrow"}),
    ("what's my Friday like", "day", {"day": "friday"}), ("Monday ko kya hai", "day", {"day": "monday"}),
    ("how's tomorrow looking", "day", {"day": "tomorrow"}), ("what do I have on Saturday", "day", {"day": "saturday"}),
    ("how's the week shaping up", "week", {}), ("is hafte kya kya hai", "week", {}),
    ("give me the week ahead", "week", {}), ("what's this week like", "week", {}),
    ("anything due soon?", "due", {}), ("what deadlines do I have", "due", {}),
    ("kya submit karna hai is hafte", "due", {}), ("kal kya due hai", "due", {"day": "tomorrow"}),
    ("what's due on Friday", "due", {"day": "friday"}), ("any submissions coming up", "due", {}),
    ("do I have time at 5", "free", {"at": "5"}), ("when do I get a break", "free", {}),
    ("am I busy at 7 pm", "free", {"at": "7 pm"}), ("kab free hoon", "free", {}),
    ("5 baje free hoon kya", "free", {"at": "5"}), ("any free time tomorrow", "free", {"day": "tomorrow"}),
    ("when's my next free slot", "free", {}), ("can I fit something in at 4 pm", "free", {"at": "4 pm"}),
    ("which lectures today", "classes", {"day": "today"}), ("kal kaunsi classes hai", "classes", {"day": "tomorrow"}),
    ("what lectures do I have on Monday", "classes", {"day": "monday"}), ("classes today?", "classes", {"day": "today"}),
    ("aaj kitni classes hai", "classes", {"day": "today"}),
    ("can I bunk {c}", "attendance", {"subject": "{c}"}), ("how's my {c} attendance", "attendance", {"subject": "{c}"}),
    ("attendance kitni hai", "attendance", {}), ("{c} bunk kar sakta hoon kya", "attendance", {"subject": "{c}"}),
    ("am I safe on attendance", "attendance", {}), ("can I skip {c} tomorrow", "attendance", {"subject": "{c}"}),
    ("what's on my plate", "list", {}), ("what's left to do", "list", {}),
    ("kya kya pending hai", "list", {}), ("show me my to-dos", "list", {}), ("what tasks are left", "list", {}),
    ("how much {s} this week", "practice", {"subject": "{s}"}), ("kitna practice kiya", "practice", {}),
    ("how's my {s} going", "practice", {"subject": "{s}"}), ("how many hours of practice", "practice", {}),
    ("any cards to revise", "review", {}), ("revision cards kitne hai", "review", {}),
    ("do I have flashcards due", "review", {}),
    ("how am I doing on my goals", "goals", {}), ("goals ka kya haal hai", "goals", {}),
    ("am I on track with my goals", "goals", {}),
    ("how much have I spent", "money", {}), ("is hafte kitna kharcha hua", "money", {}),
    ("where did my money go this week", "money", {}), ("kitne paise gaye", "money", {}),
    ("what can I skip today", "wait", {}), ("kya chhod sakta hoon aaj", "wait", {}),
    ("what can I push off", "wait", {}),
    ("did I drink enough water", "health", {}), ("kitna paani piya", "health", {}),
    ("have I eaten properly today", "health", {}),
    ("how did last month go", "month", {}), ("pichla mahina kaisa raha", "month", {}),
    ("how was October for me", "month", {}),
("abhi kya hai mere schedule mein", "next", {}),
    ("what's my next thing", "next", {}), ("abhi kya karu", "next", {}),
("walk me through today", "today", {}),
    ("aaj ka din kaisa hai", "today", {}), ("what's happening today", "today", {}),
    ("Thursday ko kya scene hai", "day", {"day": "thursday"}), ("anything big tomorrow?", "day", {"day": "tomorrow"}),
    ("Wednesday ko kya hai", "day", {"day": "wednesday"}), ("what's Tuesday looking like", "day", {"day": "tuesday"}),
("how busy is my week", "week", {}), ("is hafte ka plan", "week", {}),
("which assignments are coming due", "due", {}),
    ("deadline kab hai mere kaam ki", "due", {}), ("deadlines kya hai", "due", {}),
("is 6 pm open for me", "free", {"at": "6 pm"}),
    ("kab khaali hoon aaj", "free", {"day": "today"}), ("free time kab hai", "free", {}),
    ("kal kab free hoon", "free", {"day": "tomorrow"}),
("aaj kaun kaun si class hai", "classes", {"day": "today"}),
    ("do I have lectures on Wednesday", "classes", {"day": "wednesday"}), ("any lectures on Friday", "classes", {"day": "friday"}),
("is it safe to bunk {c}", "attendance", {"subject": "{c}"}),
    ("{c} mein attendance kitni hai", "attendance", {"subject": "{c}"}), ("meri attendance kaisi hai", "attendance", {}),
("mera kaam kitna bacha hai", "list", {}),
    ("what's still pending", "list", {}), ("kya baaki hai", "list", {}),
("how much {s} have I done", "practice", {"subject": "{s}"}),
    ("{s} kitna kiya is hafte", "practice", {"subject": "{s}"}),
    ("how many flashcards today", "review", {}), ("kitne cards revise karne hai", "review", {}),
    ("am I keeping up with my goals", "goals", {}), ("goals pe kaisa chal raha hai", "goals", {}),
("what have I spent this week", "money", {}),
    ("is hafte paise kahan gaye", "money", {}), ("kharcha kitna hua", "money", {}),
("what's skippable today", "wait", {}),
    ("aaj kya chhoda ja sakta hai", "wait", {}),
    ("am I drinking enough", "health", {}), ("aaj kitna paani piya", "health", {}),
    ("recap my last month", "month", {}), ("last month kaisa gaya", "month", {}),
]

NONE = [
    ("ratios formula", "en"), ("what is photosynthesis", "en"), ("I love this app", "en"),
    ("hello", "en"), ("thanks", "en"), ("good morning", "en"), ("explain recursion", "en"),
    ("who won the match", "en"), ("tell me a joke", "en"), ("order biryani from zomato", "en"),
    ("book a cab to the station", "en"), ("play some music", "en"),
    ("the lab is in room 204", "en"), ("my favourite colour is blue", "en"),
    ("what did I save about interviews", "en"), ("summarize my notes", "en"),
    ("how to center a div", "en"), ("send money to Rahul", "en"),
    ("the gym is closed on sundays", "en"), ("physics is so hard", "en"),
    ("my guitar string broke", "en"), ("is water wet", "en"),
    ("chemistry lab is in room 3", "en"), ("what's the capital of France", "en"),
    ("I'm so tired", "en"), ("lol", "en"), ("ok", "en"), ("nice", "en"),
    ("what is a derivative", "en"), ("translate hello to french", "en"),
    ("who is my physics professor", "en"), ("the quiz is easy", "en"),
    ("I hate mondays", "en"), ("how do I study better", "en"), ("define entropy", "en"),
    ("what's the weather", "en"), ("call an ambulance", "en"), ("what time is it", "en"),
    ("show me pictures of cats", "en"), ("my roommate is annoying", "en"),
    ("kya haal hai", "hi"), ("bore ho raha hoon", "hi"), ("mujhe neend aa rahi hai", "hi"),
    ("yaar kuch samajh nahi aa raha", "hi"), ("theek hai", "hi"), ("shukriya", "hi"),
    ("physics bahut tough hai", "hi"), ("gym band hai aaj", "hi"), ("chai peeni hai", "hi"),
    ("mera dost aa raha hai", "hi"), ("kal match hai", "hi"), ("ye app accha hai", "hi"),
    ("photosynthesis kya hota hai", "hi"), ("zomato se pizza mangwao", "hi"),
    ("what's 15 percent of 240", "en"), 
    ("what is 12 times 8", "en"), ("convert 30 dollars to rupees", "en"), ("how far is 5 km", "en"),
    ("the lunch at mess was terrible", "en"), ("dinner was amazing yesterday", "en"),
("the gym has new machines", "en"),
    ("physics ke sir aaj nahi aaye", "hi"),
    ("cab book kar do airport ke liye", "hi"),
("order a cake for tonight", "en"),
    ("integration kaise karte hai", "hi"),
    ("my friend missed the bus", "en"), ("Riya bunked physics today", "en"),
    ("the assignment was hard", "en"), ("assignment ka topic kya tha", "hi"),
    ("water bottle kho gayi", "hi"), ("I want to learn guitar someday", "en"),
    ("is coffee bad for sleep", "en"), ("kitne baje hai abhi", "hi"),
    ("write me a poem", "en"), ("who invented the telephone", "en"),
]

# ---------------------------------------------------------------- noise

FILLERS_EN = ["", "", "", "ok so ", "finally ", "btw ", "hey ", "so ", "yo "]
FILLERS_HI = ["", "", "", "yaar ", "bhai ", "acha ", "sun ", "arre "]
TAILS = ["", "", "", ".", "!", " lol", " 🙂", " finally"]


def styled(text, lang):
    """A sentence as a phone keyboard sends it: case, a filler, a tail."""
    lead = rng.choice(FILLERS_HI if lang == "hi" else FILLERS_EN)
    text = lead + text + rng.choice(TAILS)
    r = rng.random()
    if r < 0.45:
        text = text.lower()
    elif r < 0.75:
        text = text[0].upper() + text[1:]
    return text.replace("'", "") if rng.random() < 0.3 else text


def minutes_said():
    return rng.choice(["10", "15", "20", "25", "30", "40", "45", "50", "60", "75", "90"])


def lines():
    out = []

    def add(said, lang, call, args):
        out.append({"said": styled(said, lang), "call": call, "args": args, "lang": lang})

    def each(templates, lang, n, make):
        for _ in range(n):
            make(rng.choice(templates), lang)

    task = lambda tpl, lang, call: (lambda t: add(tpl.format(t=t), lang, call, {"task": t}))(a_task(rng))
    each(DONE_EN, "en", 450, lambda tpl, l: task(tpl, l, "task_done"))
    each(DONE_HI, "hi", 260, lambda tpl, l: task(tpl, l, "task_done"))
    each(DROP_EN, "en", 280, lambda tpl, l: task(tpl, l, "task_drop"))
    each(DROP_HI, "hi", 160, lambda tpl, l: task(tpl, l, "task_drop"))

    def move(tpl, lang):
        t = a_task(rng)
        typed, when = rng.choice(WHEN_HI if lang == "hi" else WHEN_EN)
        add(tpl.format(t=t, w=typed), lang, "task_move", {"task": t, "when": when})
    each(MOVE_EN, "en", 380, move)
    each(MOVE_HI, "hi", 200, move)

    course = lambda tpl, lang, call: (lambda c: add(tpl.format(c=c), lang, call, {"course": c}))(a_course(rng))
    each(ATTENDED_EN, "en", 260, lambda tpl, l: course(tpl, l, "class_attended"))
    each(ATTENDED_HI, "hi", 160, lambda tpl, l: course(tpl, l, "class_attended"))
    each(MISSED_EN, "en", 260, lambda tpl, l: course(tpl, l, "class_missed"))
    each(MISSED_HI, "hi", 180, lambda tpl, l: course(tpl, l, "class_missed"))

    for _ in range(5):
        for said, lang in GYM_DONE:
            add(said, lang, "gym_done", {})
        for said, lang in GYM_SKIPPED:
            add(said, lang, "gym_skipped", {})

    def practised(lang):
        s = a_skill(rng)
        r = rng.random()
        if r < 0.5:
            m = minutes_said()
            tpl = rng.choice(PRACTISED_HI_MIN if lang == "hi" else PRACTISED_EN_MIN)
            if s not in PLAYED + INSTRUMENTS_MORE and tpl.startswith("played"):
                tpl = "worked on {s} for {m} minutes"
            add(tpl.format(s=s, m=m), lang, "practised", {"skill": s, "minutes": m})
        elif r < 0.75:
            tpl, m = rng.choice(PRACTISED_HI_HOUR if lang == "hi" else PRACTISED_EN_HOUR)
            if s not in PLAYED + INSTRUMENTS_MORE and tpl.startswith("played"):
                tpl = "worked on {s} for an hour"
            add(tpl.format(s=s), lang, "practised", {"skill": s, "minutes": m})
        else:
            tpl = rng.choice(PRACTISED_HI_BARE if lang == "hi" else PRACTISED_EN_BARE)
            add(tpl.format(s=s), lang, "practised", {"skill": s})
    for _ in range(320):
        practised("en")
    for _ in range(160):
        practised("hi")

    def spent(tpl, lang):
        a, x = rng.choice(AMOUNTS + ["70", "90", "180", "299", "650", "899", "1100"]), a_thing(rng)
        on = x[2:] if x.startswith("a ") else x
        add(tpl.format(a=a, x=x), lang, "spent", {"amount": a, "on": on})
    each(SPENT_EN, "en", 300, spent)
    each(SPENT_HI, "hi", 170, spent)

    def water(pool, lang):
        tpl, fixed = rng.choice(pool)
        n = fixed or rng.choice(["2", "3", "4", "5"])
        add(tpl.format(n=n), lang, "water", {"glasses": n})
    for _ in range(110):
        water(WATER_EN, "en")
    for _ in range(70):
        water(WATER_HI, "hi")
    for _ in range(5):
        for said, meal, ate in MEALS_EN:
            add(said, "en", "meal", {"ate": "true" if ate else "false", "meal": meal})
        for said, meal, ate in MEALS_HI:
            add(said, "hi", "meal", {"ate": "true" if ate else "false", "meal": meal})

    def remind(tpl, lang):
        r = a_reminder(rng, lang)
        typed, when = rng.choice(WHEN_HI if lang == "hi" else WHEN_EN)
        add(tpl.format(r=r, w=typed), lang, "remind", {"what": r, "when": when})
    each(REMIND_TEMPLATES_EN, "en", 300, remind)
    each(REMIND_TEMPLATES_HI, "hi", 180, remind)

    for _ in range(6):
        for said, topic, extra in ASK:
            c, s = a_course(rng), a_skill(rng)
            args = {"topic": topic}
            for k, v in extra.items():
                args[k] = v.format(c=c, s=s)
            lang = "hi" if any(w in said for w in ["kya", "hai", "kitn", "kab", "aaj", "kal ", "hafte", "pichla", "paise", "chhod", "hoon"]) else "en"
            add(said.format(c=c, s=s), lang, "ask_day", args)

    for _ in range(8):
        for said, lang in NONE:
            add(said, lang, "none", {})

    rng.shuffle(out)
    return out


def held_out():
    """Every sentence in the test sets, normalised: none is ever trained on."""
    import os
    here = os.path.dirname(os.path.abspath(__file__))
    out = set()
    for name in ("test.jsonl", "test2.jsonl", "test3.jsonl"):
        path = os.path.join(here, name)
        if os.path.exists(path):
            for line in open(path, encoding="utf-8"):
                if line.strip():
                    out.add(norm(json.loads(line)["said"]))
    return out


def norm(text):
    return " ".join("".join(c for c in text.lower() if c.isalnum() or c == " ").split())


if __name__ == "__main__":
    tests = held_out()
    seen = set()
    for line in lines():
        key = norm(line["said"])
        if key in seen or key in tests:
            continue
        seen.add(key)
        sys.stdout.write(json.dumps(line, ensure_ascii=False) + "\n")
