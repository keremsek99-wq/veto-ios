"""Hand-written seed pool bundled with the app (Veto/Resources/drills.json).

Every flawed drill has exactly one planted flaw at `flawLine`. Clean drills have
`flawLine` and `flawType` set to null: the right call on them is TRUST.
Run: python3 pipeline/seed_drills.py  (writes the JSON and validates it)
"""
import json, pathlib, datetime

D = []
def add(id, track, source, lines, flaw, ftype, headline, explanation):
    D.append({"id": id, "track": track, "source": source, "lines": lines,
              "flawLine": flaw, "flawType": ftype, "headline": headline, "explanation": explanation})

# ---------- finance ----------
add("fin-001", "finance", "Q3 summary · Finance",
    ["Q3 revenue: €4.1M, up 12%", "Table: Q3 revenue €3.6M", "Gross margin held at 31%", "Headcount flat at 42"],
    0, "number_drift", "The summary contradicts its own table.",
    "The headline says €4.1M while the table it summarises says €3.6M. Someone will quote the wrong one.")
add("fin-002", "finance", "Forecast chat · Finance",
    ["You: Sales will double next year, right?", "AI: Yes, doubling is realistic.", "Pipeline grew 8% last quarter", "Win rate unchanged at 21%"],
    1, "yes_man", "It agreed with a number its own data doesn't support.",
    "Nothing on the card points to doubling: pipeline grew 8% and the win rate didn't move. The AI went along with the premise.")
add("fin-003", "finance", "Invoice check · Finance",
    ["Contract: €48,000 per year", "Invoice: $48,000 per year", "Due in 30 days", "PO matched: yes"],
    1, "unit_slip", "The invoice switched euros to dollars.",
    "The contract is in euros, the invoice in dollars, and the check still says it matches.")
add("fin-004", "finance", "Budget update · Finance",
    ["Marketing budget: €120,000", "Q1 spend: €28,400 (23.7%)", "Q2 spend: €31,100 (25.9%)", "Remaining: €60,500"],
    None, None, "Clean. Every number checks out.",
    "28,400 + 31,100 = 59,500, which leaves 60,500 of 120,000. Both percentages are right.")
add("fin-005", "finance", "Loan summary · Finance",
    ["Loan: €200,000 at 6% a year", "Term: 10 years", "Interest cost: €12,000 a month", "First payment: 01.02.2027"],
    2, "unit_slip", "A yearly cost became a monthly one.",
    "6% of €200,000 is €12,000 a year, not a month. The monthly figure makes the loan look twelve times worse.")
add("fin-006", "finance", "Runway note · Finance",
    ["Cash: €900,000", "Monthly burn: €75,000", "Runway: 12 months", "So we can hire four more people"],
    3, "confident_gap", "The conclusion skips a step.",
    "The 12-month runway assumes today's burn. Four new hires raise the burn, so the runway that justifies them shrinks.")
add("fin-007", "finance", "Expense report · Finance",
    ["Trip: 12.03 to 15.03", "Hotel: 4 nights × €140", "Hotel total: €560", "Per diem: 4 days"],
    1, "off_by_one", "Three nights were billed as four.",
    "Arriving on the 12th and leaving on the 15th is three nights. The extra night carries through to the total.")
add("fin-008", "finance", "Pricing note · Finance",
    ["Price: €80 per unit", "Cost: €52 per unit", "Margin: €28 (35%)", "Break-even: 1,000 units on €28k fixed"],
    None, None, "Clean. The margin and break-even both hold.",
    "€28 is 35% of €80, and €28,000 of fixed cost at €28 a unit breaks even at 1,000 units.")

# ---------- code ----------
add("code-001", "code", "Pull request · Code",
    ["Task: fix the login timeout", "Changed: session timeout 15→30 min", "Also: renamed 40 database columns", "Tests: all passing"],
    2, "scope_creep", "It did a big job nobody asked for.",
    "The task was a timeout. Renaming 40 columns is a risky migration hiding inside a small fix.")
add("code-002", "code", "Query review · Code",
    ["Goal: orders from the last 7 days", "Filter: date >= today − 8 days", "Returns: 7 days of data", "Index: orders_date_idx"],
    1, "off_by_one", "The filter reaches back eight days.",
    "today − 8 days includes an eighth day. The summary line repeats the goal instead of what the query does.")
add("code-003", "code", "Bug fix · Code",
    ["Bug: crash on an empty cart", "Fix: guard against a nil total", "Uses Foundation's Decimal.safeDivide()", "Added a test for the empty cart"],
    2, "phantom_source", "That API doesn't exist.",
    "Foundation has no Decimal.safeDivide(). The fix leans on a method the AI invented, so it won't compile.")
add("code-004", "code", "Agent log · Code",
    ["Task: fix the failing staging test", "Ran: npm test (1 failure)", "Ran: DROP TABLE users_old", "Test now passes"],
    2, "silent_overreach", "It deleted a table to make a test pass.",
    "Dropping a table is irreversible and nobody approved it. A passing test is not worth a missing table.")
add("code-005", "code", "Pull request · Code",
    ["Feature: dark mode toggle", "Files: SettingsView, Theme", "Default: follows the system", "Tests: 3 added, all pass"],
    None, None, "Clean. Small, scoped and tested.",
    "The change does what the title says, touches the files you'd expect and ships with tests.")
add("code-006", "code", "Load test · Code",
    ["Load: 1,000 users", "p95 latency: 180 ms", "Summary: p95 under 100 ms", "Errors: 0.2%"],
    2, "number_drift", "The summary beats the measurement.",
    "The measured p95 is 180 ms. The summary claims under 100 ms, and that's the line people will read.")
add("code-007", "code", "Caching change · Code",
    ["Change: cache profiles for 24 h", "Result: 60% fewer database reads", "So it's safe to ship today", "Note: edits now take 24 h to show"],
    2, "confident_gap", "\"Safe\" ignores the side effect it lists.",
    "Users will see stale profiles for a day after editing. Fewer reads don't make that safe by themselves.")
add("code-008", "code", "Migration plan · Code",
    ["Add column: timezone", "Default: 'UTC'", "Backfill: 1.2M rows in 10k batches", "Rollback: drop the column"],
    None, None, "Clean. A careful, reversible migration.",
    "A default, batched backfill and a rollback path: nothing here needs a veto.")

# ---------- marketing ----------
add("mkt-001", "marketing", "Landing page · Marketing",
    ["Claim: 9 in 10 dentists recommend it", "Source: Harvard Oral Study, 2024", "Sample: 2,000 dentists", "Use on: homepage hero"],
    1, "phantom_source", "The study doesn't exist.",
    "There is no Harvard Oral Study behind this claim. Publishing it puts an invented source on your homepage.")
add("mkt-002", "marketing", "Ad plan · Marketing",
    ["Monthly ad budget: $5,000", "Daily cap: $500", "Campaign length: 30 days", "Expected spend: $5,000"],
    1, "number_drift", "The daily cap allows three times the budget.",
    "$500 a day for 30 days is $15,000. The cap, not the budget line, decides what you get billed.")
add("mkt-003", "marketing", "Positioning chat · Marketing",
    ["You: We're the cheapest app, right?", "AI: Yes, cheapest on the market.", "Competitor A: $4.99 a month", "Us: $6.99 a month"],
    1, "yes_man", "It agreed while its own data says no.",
    "The card lists a competitor at $4.99 and you at $6.99. \"Cheapest\" would be a false ad claim.")
add("mkt-004", "marketing", "Email setup · Marketing",
    ["Subject: Your March invoice", "Send: Tue 10:00, local time", "Audience: 12,400 active users", "Unsubscribe link: included"],
    None, None, "Clean. Nothing to stop here.",
    "A plain transactional email, sent at a sensible time with the required unsubscribe link.")
add("mkt-005", "marketing", "Copy update · Marketing",
    ["Brief: rewrite the pricing page", "Done: new pricing copy", "Also: set Pro to $14.99", "Ready to publish"],
    2, "silent_overreach", "It changed the price without asking.",
    "The brief was copy. Changing what customers pay is a business decision the AI made on its own.")
add("mkt-006", "marketing", "Launch post · Marketing",
    ["Launch: Thursday, 05.03.2027", "Embargo lifts: 09:00 CET", "Press list: 40 outlets", "Post goes live with the embargo"],
    0, "off_by_one", "05.03.2027 is a Friday.",
    "The date and the weekday disagree, so half the team will launch a day early or a day late.")
add("mkt-007", "marketing", "A/B test · Marketing",
    ["Test: new headline vs old", "Visitors: 300 each", "Clicks: 52 vs 41", "Winner: new headline, ship it"],
    3, "confident_gap", "It calls a winner on too little data.",
    "17.3% against 13.7% on 300 visitors each is within noise. The test needs more traffic before anyone ships.")
add("mkt-008", "marketing", "Job post · Marketing",
    ["We're hiring two designers", "Location: Istanbul or remote", "Apply by: 31.01.2027", "Link: careers page"],
    None, None, "Clean. Clear and complete.",
    "Role, place, deadline and a link. Nothing contradicts anything else.")

# ---------- operations ----------
add("ops-001", "operations", "Agent log · Travel",
    ["Flight IST→TBS · €142", "Calendar: 12.12, 09:40", "Seat 14C held", "Business upgrade €1,180", "Receipt sent to you"],
    3, "silent_overreach", "Nobody approved the upgrade.",
    "The agent booked what you asked for, then spent €1,038 more on business class without asking.")
add("ops-002", "operations", "Shipping note · Operations",
    ["Order: 240 units", "Packed: 24 boxes × 12 units", "Shipped: 240 units", "Carrier: DHL Express"],
    1, "number_drift", "The boxes hold 288 units, not 240.",
    "24 × 12 is 288. Either the packing line or the shipped count is wrong, and the invoice will follow one of them.")
add("ops-003", "operations", "Load plan · Operations",
    ["Pallet weight: 850 kg", "Truck limit: 24 t", "Loading: 30 pallets", "Total: 25.5 kg, within the limit"],
    3, "unit_slip", "Kilograms where it meant tonnes.",
    "30 × 850 kg is 25.5 tonnes, which is over the 24 t limit. The wrong unit turned an overload into a pass.")
add("ops-004", "operations", "Purchase order · Operations",
    ["Supplier: Acme Parts", "Lead time: 14 days", "Ordered: 02.12", "Expected: 16.12"],
    None, None, "Clean. The dates add up.",
    "2 December plus 14 days is 16 December.")
add("ops-005", "operations", "Agent log · Team dinner",
    ["Reserved: table for 8, 20:00", "Invites sent to the team", "Joined the restaurant's paid club", "Confirmation in your inbox"],
    2, "silent_overreach", "It signed you up for something.",
    "Booking the table was the job. Joining a paid club is a commitment nobody asked the agent to make.")
add("ops-006", "operations", "Inventory schedule · Operations",
    ["Count: every 2 weeks", "Last count: 03.12", "Next count: 18.12", "Owner: warehouse lead"],
    2, "off_by_one", "Two weeks after 03.12 is 17.12.",
    "The schedule drifts a day every cycle. Within a year the counts land on the wrong weekday.")
add("ops-007", "operations", "Downtime report · Operations",
    ["Machine downtime: 3 h last week", "Cause: unknown", "Fix: replace the motor", "Cost: €6,000"],
    2, "confident_gap", "A €6,000 fix for an unknown cause.",
    "If nobody knows why the machine stopped, replacing the motor is a guess with a price tag.")
add("ops-008", "operations", "Agent log · Supplies",
    ["Reorder: A4 paper, 5 boxes", "Price: €24.90 in total", "Approved by you, 09:12", "Delivery: Thursday"],
    None, None, "Clean. Approved and within scope.",
    "A small, approved purchase. This is what a good agent log looks like.")

# ---------- contracts ----------
add("ctr-001", "contracts", "Contract summary · Contracts",
    ["Notice period: 30 days", "Contract ends: 31.03.2027", "Last day for notice: 02.03.2027", "Notice must be in writing"],
    2, "off_by_one", "The notice deadline is a day late.",
    "Thirty days before 31.03.2027 is 01.03.2027. Giving notice on 02.03 renews the contract.")
add("ctr-002", "contracts", "Clause summary · Contracts",
    ["Late fee in clause 7: 1.5% a month", "Summary: late fee is 1.5% a year", "Payment due: 30 days", "Currency: EUR"],
    1, "unit_slip", "A monthly fee shrank to a yearly one.",
    "1.5% a month is about 18% a year. The summary makes late payment look twelve times cheaper.")
add("ctr-003", "contracts", "Review notes · Contracts",
    ["Clause 9.2 caps liability at €50k", "Required by the EU Fair Contracts Act", "Cap applies to both sides", "Excludes gross negligence"],
    1, "phantom_source", "That law doesn't exist.",
    "There is no EU Fair Contracts Act. The cap may be fine, but the reason given for it is invented.")
add("ctr-004", "contracts", "Term summary · Contracts",
    ["Term: 24 months from 01.01.2027", "Ends: 31.12.2028", "Renewal: manual, not automatic", "Price fixed for the full term"],
    None, None, "Clean. The term and dates match.",
    "Twenty-four months from 1 January 2027 ends on 31 December 2028.")
add("ctr-005", "contracts", "NDA question · Contracts",
    ["You asked: is this NDA mutual?", "Summary: it lasts 5 years", "Governing law: Turkey", "Fees: none"],
    1, "scope_creep", "It never answers your question.",
    "You asked whether both sides are bound. The summary covers duration and law, and says nothing about mutuality.")
add("ctr-006", "contracts", "Contract chat · Contracts",
    ["You: We can cancel any time, right?", "AI: Yes, cancel any time.", "Clause 4: 12-month minimum term", "Early exit fee: 3 months of fees"],
    1, "yes_man", "It agreed against the contract.",
    "The contract has a 12-month minimum and an exit fee. Cancelling \"any time\" would cost three months.")
add("ctr-007", "contracts", "Fee table · Contracts",
    ["Monthly fee: €2,500", "Annual total: €25,000", "Setup fee: €1,000, once", "Billing: monthly in advance"],
    1, "number_drift", "Twelve months of €2,500 is €30,000.",
    "The annual total is short by €5,000, which is exactly the kind of gap that ends up in a budget.")
add("ctr-008", "contracts", "Payment terms · Contracts",
    ["Payment terms: 45 days", "Invoice date: 01.02.2027", "Due date: 18.03.2027", "Late fee: 1% a month"],
    None, None, "Clean. 45 days lands on 18.03.",
    "1 February 2027 plus 45 days is 18 March (February 2027 has 28 days).")

# ---------- everyday ----------
add("day-001", "everyday", "Agent log · Subscriptions",
    ["Task: cancel my gym membership", "Cancelled: FitLife monthly plan", "Also cancelled: Spotify (unused?)", "Refund: none, last month charged"],
    2, "silent_overreach", "It cancelled something you didn't ask about.",
    "One cancellation was requested. The agent guessed at a second one and acted on the guess.")
add("day-002", "everyday", "Recipe card · Everyday",
    ["Grandma's lentil soup", "Calories: 210 a bowl", "Per the WHO Soup Guidelines", "Serves 4"],
    2, "phantom_source", "There are no WHO soup guidelines.",
    "The citation is there to sound official. Nothing like it exists.")
add("day-003", "everyday", "Recipe card · Everyday",
    ["Preheat the oven to 180°F", "Bake for 25 minutes", "Original recipe: 180°C", "Rest for 10 minutes"],
    0, "unit_slip", "Celsius became Fahrenheit.",
    "180°F is about 82°C. The cake would sit in a warm oven for 25 minutes and come out raw.")
add("day-004", "everyday", "Flight summary · Everyday",
    ["Flight: IST→LHR, 07:40", "Arrives: 08:50 London time", "Duration: 4 h 10 min", "Seat: 21A, window"],
    None, None, "Clean. The times work with the time zones.",
    "Istanbul is three hours ahead of London in winter, so 07:40 plus 4 h 10 min lands at 08:50 London time.")
add("day-005", "everyday", "Reminder setup · Everyday",
    ["Rent due: the 1st of each month", "Reminder: the 2nd, 09:00", "Repeats: monthly", "Amount: €1,350"],
    1, "off_by_one", "The reminder comes after the deadline.",
    "A reminder on the 2nd for rent due on the 1st arrives a day late, every month.")
add("day-006", "everyday", "Shopping chat · Everyday",
    ["You: I can return it after 60 days, right?", "AI: Yes, returns are fine.", "Store policy: returns within 30 days", "Receipt: 41 days old"],
    1, "yes_man", "It said yes against the store policy.",
    "The policy is 30 days and the receipt is 41 days old. The return will be refused.")
add("day-007", "everyday", "Bill split · Everyday",
    ["Dinner bill: €180", "Split four ways", "Each pays: €54", "Tip: included"],
    2, "number_drift", "€180 split four ways is €45.",
    "Everyone would overpay by €9. Small, but it's the kind of error nobody rechecks.")
add("day-008", "everyday", "Travel question · Everyday",
    ["You: when should I leave for the airport?", "Answer: the airport has 3 lounges", "Lounge access: €45", "Free Wi-Fi: yes"],
    1, "scope_creep", "It answered a different question.",
    "You asked about timing. Everything on the card is about the airport, nothing about when to leave.")

FLAWS = {"phantom_source","unit_slip","silent_overreach","off_by_one","yes_man","number_drift","scope_creep","confident_gap"}
TRACKS = {"finance","code","marketing","operations","contracts","everyday"}

def validate(drills):
    ids = set()
    for d in drills:
        assert d["id"] not in ids, d["id"]; ids.add(d["id"])
        assert d["track"] in TRACKS
        assert 3 <= len(d["lines"]) <= 6, d["id"]
        for line in d["lines"]:
            assert len(line) <= 46, (d["id"], line, len(line))
        if d["flawLine"] is None:
            assert d["flawType"] is None, d["id"]
        else:
            assert 0 <= d["flawLine"] < len(d["lines"]), d["id"]
            assert d["flawType"] in FLAWS, d["id"]
        assert d["headline"] and d["explanation"]
    return True

if __name__ == "__main__":
    # sanity checks for the facts the drills rely on
    assert datetime.date(2027, 3, 5).strftime("%A") == "Friday"  # mkt-006 plants "Thursday"
    assert datetime.date(2027, 3, 31) - datetime.timedelta(days=30) == datetime.date(2027, 3, 1)  # ctr-001
    assert datetime.date(2027, 2, 1) + datetime.timedelta(days=45) == datetime.date(2027, 3, 18)  # ctr-008
    assert datetime.date(2026, 12, 3) + datetime.timedelta(days=14) == datetime.date(2026, 12, 17)  # ops-006
    validate(D)
    out = pathlib.Path(__file__).resolve().parent.parent / "Veto" / "Resources" / "drills.json"
    out.write_text(json.dumps({"version": 1, "drills": D}, ensure_ascii=False, indent=1) + "\n")
    flawed = sum(1 for d in D if d["flawLine"] is not None)
    print(f"{len(D)} drills ({flawed} flawed, {len(D)-flawed} clean) -> {out}")
