# Spend Tracker Agent: architecture and flow

Make + Claude + Google Sheets + GitHub Pages. This document describes the architecture and flow of the agent. The full requirements are in [spec.md](spec.md).

The system has five parts ("lanes"): the Android phone, Make scenario 1 (ingest a payment), the Google Sheet (memory), Make scenario 2 (update a category) and the dashboard.

## Overview

```mermaid
flowchart LR
    P["1. Android phone<br/>Bit notification + MacroDroid"]
    S1["2. Make scenario 1<br/>Ingest payment"]
    DB[("3. Google Sheet<br/>memory / DB")]
    S2["4. Make scenario 2<br/>Update category"]
    D["5. Dashboard<br/>GitHub Pages"]
    GA["GitHub Actions<br/>Send test payment"]

    P -- "HTTPS POST (form fields + token)" --> S1
    GA -. "simulated notification (test)" .-> S1
    S1 -- "write row / auto rule" --> DB
    DB -- "read rules, history" --> S1
    D -- "READ (gviz CSV or Apps Script)" --> DB
    D -- "HTTPS POST (token, month, id, new_category, remember)" --> S2
    S2 -- "update row / add rule" --> DB
```

## 1. Android phone (trigger source)

| Component | Details |
| --- | --- |
| **Bit notification (LIVE)** | Title: קיבלו את הכסף שהעברת<br>Body: ההעברה שביצעת ל{payee} בסך {amount} ש"ח ב-{dd/mm} הושלמה בהצלחה!<br>No year, time, note or ID. |
| **Google Wallet / credit-card notification (DESIGN ONLY)** | Simulated payloads, wording assumed. The card is shown as the last 4 digits (for example ****1234). |
| **MacroDroid** (Android automation) | Trigger: a notification from the Bit app **and** text containing "ההעברה שביצעת".<br>Action: HTTP POST (form-encoded fields) with the secret token.<br>Every other notification is ignored (privacy). Battery setting: unrestricted. |
| **Simulated test sender** | A MacroDroid test button or Postman, which posts fake Hebrew or card payloads to webhook 1. |

```mermaid
flowchart LR
    BIT["Bit notification<br/>(LIVE)"] --> MD["MacroDroid"]
    CARD["Google Wallet / card notification<br/>(DESIGN ONLY)"] -.-> MD
    MD -- "HTTPS POST (form fields + token)" --> WH1(["Make webhook 1"])
    TEST["Simulated test sender<br/>(MacroDroid test / Postman)"] -.-> WH1
```

## 2. Make scenario 1: Ingest payment (webhook)

Scenario settings: sequential processing on (one payment at a time).

```mermaid
flowchart TD
    A["1. Custom webhook (trigger)<br/>token, app, title, text<br/>(+ arrived_at from the test script)"] --> B{"2. Filter: Token valid?"}
    B -- No --> B1(["Run stops, nothing written"])
    B -- Yes --> C["3. Set multiple variables<br/>payee, amount, currency = ILS, method = bit<br/>timestamp = arrived_at or Make's clock<br/>month = YYYY-MM, id = md5(text + minute), last_word"]
    C --> D["4. Google Sheets: Add a Sheet<br/>title = month"]
    D -. "error: tab exists" .-> D1["Resume"]
    D --> R{{"5. Router"}}
    D1 --> R
    R -- "route 1 (first)<br/>filter: tab was just created" --> H["5a. Google Sheets: Add a Row<br/>header row in the new tab"]
    R -- "route 2" --> E["6. Google Sheets: Search Rows<br/>month tab, column A = id"]
    E --> E2["7. Numeric aggregator<br/>SUM of found row numbers"]
    E2 --> F{"8. Filter: Not a duplicate?<br/>result = 0"}
    F -- No --> F1(["Duplicate ignored<br/>END"])
    F -- Yes --> G["9. Google Sheets: Search Rows<br/>Payees tab, all rows"]
    G --> G2["10. Text aggregator<br/>one line per rule"]
    G2 --> I["11. Google Contacts: Search Contacts<br/>query = last_word<br/>limit 15 (25 for very common family names)"]
    I --> I2["12. Text aggregator<br/>contact display names"]
    I2 --> J["13. Anthropic Claude: Create a Prompt<br/>claude-sonnet-5-5, effort low, ONE call<br/>web search (max 2), JSON schema output"]
    J -. "error" .-> J1["Resume<br/>empty answer = unrecognized, 0"]
    J --> M["14. Google Sheets: Add a Row<br/>month tab, status = auto<br/>category = Claude's if confidence >= 0.6 and valid key,<br/>else unrecognized"]
    J1 --> M
    M --> N{"15. Filter: Learned from web?<br/>source = web AND confidence >= 0.8<br/>AND category not unrecognized"}
    N -- Yes --> N1["Google Sheets: Add a Row<br/>Payees tab, source = auto_web"]

    I -. names .-> X1[("Google Contacts")]
    J -. "prompt / JSON" .-> X2["Anthropic API<br/>Claude Sonnet 5.5 + web search"]
```

Notes:
- The phone sends its fields as query parameters; Make's own clock gives the arrival time.
- The duplicate check uses an aggregator because the search outputs nothing when there is no match.
- Claude's answer is forced to JSON with a schema, and Make splits it into fields, so there is no Parse JSON step.
- A failed Claude call still writes the row (unrecognized, confidence 0), so no payment is lost.
- There is no webhook response module: Make answers "Accepted" by itself.

## 3. Google Sheet (memory / database)

Memory is these tabs. There is no other database.

| Tab | Contents |
| --- | --- |
| **Transaction tabs** (one tab per month, 2026-08 ... 2026-11) | id, timestamp, payee, raw_notification, amount, currency, method, card_last4, category, confidence, status |
| **Payees** (taught memory) | payee, your_label, typical_amount, category, note, created, source (`user` or `auto_web`) |
| **Categories** | 10 keys + display names + colours: parking, fuel, groceries, shopping_clothes, shopping_toys, shopping_school_equipment, eating_out, extracurricular, donations, unrecognized |
| **Contacts** (optional fallback for step 11) | name only: exported Google Contacts names |

Only the last 4 digits of a card are stored, and no year is stored beyond the timestamp.

Who touches the tabs:

| Step | Tab | Operation |
| --- | --- | --- |
| Scenario 1, step 4 | Month tab | add tab |
| Scenario 1, step 5a | Month tab | header row (new tab only) |
| Scenario 1, step 6 | Month tab | read (duplicate check) |
| Scenario 1, step 9 | Payees | read rules |
| Scenario 1, step 14 | Month tab | write row |
| Scenario 1, step 15 | Payees | auto rule |
| Scenario 2, step 4 | Month tab | read |
| Scenario 2, step 5 | Month tab | update row |
| Scenario 2, step 7 | Payees | read |
| Scenario 2, step 8 | Payees | add / update rule |
| Dashboard data loader | Every month tab, Payees, Categories | read (every 15 s) |

## 4. Make scenario 2: Update category (webhook)

```mermaid
flowchart TD
    A["1. Custom webhook (trigger)<br/>JSON from dashboard: token, month, id, new_category,<br/>remember {payee, label, note, typical_amount}"] --> B{"2. Token valid?"}
    B -- No --> B1(["Webhook response 403<br/>END"])
    B -- Yes --> C{"3. new_category is one of the 10 keys<br/>AND month is YYYY-MM?"}
    C -- No --> C1(["Webhook response 400<br/>END"])
    C -- Yes --> D["4. Google Sheets: Search Rows<br/>Tab = month, filter id = id"]
    D --> E["5. Google Sheets: Update a Row<br/>category = new_category<br/>status = manually_corrected, confidence = 1"]
    E --> F{"6. remember = true?"}
    F -- "No (skip)" --> I
    F -- Yes --> G["7. Google Sheets: Search Rows<br/>Tab = Payees, filter payee = payee"]
    G --> H["8. Router: found? Update a Row : Add a Row<br/>Tab = Payees: payee, your_label, typical_amount,<br/>category, note, created, source = user"]
    H --> I(["9. Webhook response<br/>200 { ok: true }"])
```

## 5. Dashboard (GitHub Pages)

**Live:** https://missshlomiyefet.github.io/spend-tracker-agent/. It is one static file, `docs/index.html`, published from `main` /docs. The details are in [spec.md section 9](spec.md#9-dashboard-github-pages).

### 5.1 Loading and refreshing

```mermaid
flowchart TD
    A["Open dashboard<br/>docs/index.html on GitHub Pages<br/>empty frame drawn at once, live dot pulses"] --> B["Data loader, all requests in parallel<br/>gviz CSV: Categories, Payees and every month tab<br/>from 2026-08 to the current month<br/>cache-busting parameter + no-store"]
    B --> C{"Request OK?"}
    C -- "No" --> C1["Keep the last data<br/>gray dot: loading error, retrying"]
    C -- "Yes" --> D["Clean the rows<br/>keep only rows whose timestamp starts with the month<br/>(a missing tab returns the FIRST tab)<br/>normalize the 3 timestamp formats"]
    D --> E{"New payment id<br/>since the last load?"}
    E -- "Yes" --> E1["Toast: new payment<br/>switch to its month<br/>highlight the row for 60 s"]
    E -- "No" --> F
    E1 --> F["Render<br/>cards: total, count, unrecognized<br/>bar per category, payment list"]
    C1 --> T
    F --> T(["Wait 15 s<br/>skipped while the browser tab is hidden<br/>or press refresh"])
    T --> B
```

### 5.2 Using the dashboard and fixing a category

```mermaid
flowchart TD
    A["Month selector<br/>one option per month tab found"] --> B["Bar chart<br/>one bar per category, color from the Categories tab<br/>hover = exact amount and count"]
    B --> C["Click a bar<br/>filters the payment list to that category<br/>click again or Show all to clear"]
    C --> D{"Move a payment"}
    D -- "Desktop" --> D1["Drag the row onto another bar"]
    D -- "Phone" --> D2["Pick a category in the row's<br/>move to… list"]
    D1 --> E["Dialog: Remember this payee?<br/>optional label and note"]
    D2 --> E
    E --> F{"Scenario 2 URL and token<br/>saved in this browser? (⚙)"}
    F -- "No" --> F1(["Toast: scenario 2 isn't configured<br/>nothing is sent"])
    F -- "Yes" --> G["Show the new category at once<br/>(optimistic, up to 90 s)"]
    G -- "HTTPS POST JSON<br/>token, month, id, new_category, remember" --> W2(["Make scenario 2<br/>webhook"])
    W2 -. "sheet updated, next refresh confirms" .-> B
```

### 5.3 Live test for reviewers

A reviewer starts a test from GitHub Actions and watches the dashboard. The workflow sends the same request MacroDroid sends, so the whole scenario 1 runs for real.

```mermaid
sequenceDiagram
    actor R as Reviewer
    participant GA as GitHub Actions<br/>Send test payment
    participant S1 as Make scenario 1
    participant AI as Claude
    participant DB as Google Sheet
    participant D as Dashboard

    R->>GA: Run workflow (pick a test case)
    Note over GA: URL and token come from the<br/>MAKE_WEBHOOK_URL and MAKE_TOKEN secrets
    GA->>S1: HTTPS POST token, app, title, text, arrived_at
    S1->>DB: duplicate check, read rules
    S1->>AI: classify
    AI-->>S1: category, confidence, source
    S1->>DB: add the row to the month tab
    loop every 15 seconds
        D->>DB: read the tabs (gviz CSV)
    end
    D-->>R: toast + highlighted row, bars and totals update
```

### 5.4 Design notes

| **Topic** | **How it works** |
| --- | --- |
| Colors | Category colors come from the `color` column of the Categories tab, with the same ten built into the page as a fallback. Unrecognized is gray with diagonal stripes. The interface uses CSS variables, with a dark set used automatically in dark mode. |
| Language | Hebrew, right-to-left, shekel amounts and Hebrew month names, Rubik font. |
| Mobile | Below 720px: two summary cards per row; the chart scrolls sideways inside its own panel; the list hides the category and confidence columns; the "move to…" list replaces dragging. Checked at 375px wide with no horizontal page scroll. |
| Secrets | No token or URL is in the repo. The scenario 2 URL and token live in the browser's localStorage. The test workflow uses GitHub secrets. |

## 6. Business Expense Agent (plan only, not built)

A separate Claude agent, planned in [spec.md](spec.md) section 14. It is not connected to Make: it runs on Claude Managed Agents, on a schedule, and reads the same Google Sheet. It is plan only, because today only Bit payments are captured, and parking and fuel are usually paid by card or apps.

```mermaid
flowchart TD
    T(["Schedule: 20:00 on the 28th-31st<br/>Asia/Jerusalem"]) --> D{"Is tomorrow<br/>the 1st?"}
    D -- no --> X(["End, nothing read"])
    D -- yes --> C["Claude reads the goal<br/>and everything so far"]
    C --> Q{"Claude chooses<br/>the next action"}
    Q -- "use a tool" --> TL["Run the tool:<br/>rules, expenses, calendar,<br/>Gmail, read receipt, save to Drive,<br/>record expense, ask user, suggest rule"]
    TL -- "result added" --> C
    Q -- "done" --> S(["Write the summary<br/>and stop"])
```

The loop is the cycle between "Claude chooses the next action" and "Run the tool". No code decides the order of the steps: Claude decides which expense to check, which tool to use, what to search for, when to ask the user and when the work is done.

| **Reads (Google Sheet tabs)** | **Writes (adds rows only)** |
| --- | --- |
| Month tabs (expenses), Work companies, Work cars, approved rows of Rules, answered Questions | Business expenses (ready for Hilan), Questions, suggested rules in Rules, receipt files in Drive |


## Legend

- **Solid arrows**: the live path (Bit notification).
- **Dashed arrows**: design-only or simulated paths, and calls to external services.
- **Decisions** (diamonds) are Make filters or routers.
- **Rounded boxes** are end points (a response, or a stop).
