# Testing the Spend Tracker Agent live

You can send a simulated Bit payment to the agent and watch it appear on the dashboard within about half a minute. The test sends exactly what the phone sends after a real Bit transfer, so it runs through the whole flow: Make, the duplicate check, the taught rules, the contact lookup, the Claude classification (with web search for unknown businesses) and the Google Sheet.

- **Dashboard:** https://missshlomiyefet.github.io/spend-tracker-agent/
- **Send a test:** the **Actions** tab of this repository, workflow **Send test payment**

## How to run a test

1. Open the dashboard in one browser tab. It refreshes by itself every 15 seconds.
2. In another tab, open this repository's **Actions** tab and choose **Send test payment** in the list on the left.
3. Click **Run workflow** (on the right), pick a **Test case**, and click the green **Run workflow** button.
4. Watch the dashboard. Within about 15–30 seconds:
   - a notice pops up ("תשלום חדש: …"),
   - the new payment appears highlighted in the list,
   - the bar of its category grows, and the totals change.

Running a workflow needs write access to the repository. If the **Run workflow** button is missing, ask the repository owner to add you as a collaborator.

## Test cases and expected results

| Test case | What is sent | Expected result on the dashboard | What it shows |
| --- | --- | --- | --- |
| shufersal - groceries | 412.30 NIS to שופרסל | מכולת / סופר (groceries), high confidence | A well-known business recognized from its name |
| pango - parking | 22.00 NIS to פנגו | חניה (parking) | A parking app recognized from its name |
| piano teacher 120 - taught rule | 120.00 NIS to שירה לייבל | חוגים (extracurricular), confidence 0.95 or more, label "Piano teacher" | A rule the user taught (Payees tab) wins |
| piano teacher 240 - two lessons | 240.00 NIS to שירה לייבל | חוגים (extracurricular), confidence about 0.9 | Twice the usual amount is treated as two lessons |
| piano teacher 300 - unusual amount | 300.00 NIS to שירה לייבל | חוגים (extracurricular), lower confidence (about 0.7–0.8) | The rule still applies, with less certainty |
| dana levi - person, no rule | 85.00 NIS to דנה לוי | לא מזוהה (unrecognized), unless a contact clearly identifies her | A person's name alone is never enough |
| roei - first name only | 1.00 NIS to רועי | לא מזוהה (unrecognized), low confidence | Several contacts share this first name, so contacts are ignored |
| dvarim yafim ltd - web lookup | 150.00 NIS to דברים יפים בע"מ | Usually קניות - צעצועים (toys): the company behind the Eden 2000 toy chain. If Claude's confidence is 0.8 or more, a new rule with source auto_web is added to the Payees tab | Web search for an unknown business, and learning from it |
| custom | Any payee and amount you type | Depends on the name | Try your own names, for example a supermarket, a cafe or a charity |

**Duplicate test:** tick **Send the same notification twice** with any case. Only **one** row appears, because the second copy has the same id and the flow stops before calling Claude.

## Notes

- New payments go to the tab of the current month (for example `2026-12`), which the agent creates automatically. The dashboard switches to that month when a new payment arrives.
- Confidence varies a little between runs for borderline cases (for example the web lookup), because the model is not deterministic. The thresholds handle this: below 0.6 a payment becomes unrecognized, and only 0.8 or more creates an automatic rule.
- The months August to November 2026 contain fake data for the demo.
- Dragging a payment to another category on the dashboard needs Make scenario 2, which is not built yet. Until then the dashboard explains this instead of saving.
- The webhook URL and the token are stored as GitHub secrets and are never shown in the logs.
