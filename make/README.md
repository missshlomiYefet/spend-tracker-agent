# Make blueprints

| File | Scenario |
| --- | --- |
| [scenario-1-ingest-payment.blueprint.json](scenario-1-ingest-payment.blueprint.json) | Scenario 1, "Ingest payment": webhook → token check → month tab → duplicate check → Payees rules → Google Contacts → Claude → write the row (and an auto_web rule). Described step by step in spec.md section 7.1. |

Scenario 2 (update a category from the dashboard) is not built yet.

## What was removed

- The secret token in the "Token valid" filter is replaced with `YOUR_SECRET_TOKEN`.
- The Google connection name, which contained an email address, is replaced with "Google connection".

The file never contained the Anthropic API key, Google credentials or the webhook URL. Make keeps those in the connections and the webhook, not in the blueprint.

## How to import

1. In Make, create a new scenario, open the **⋯** menu at the bottom and choose **Import Blueprint**, then select the JSON file.
2. Choose your own connections: Google (Sheets and Contacts) and Anthropic Claude.
3. In the webhook module, create a new webhook, then copy its URL into MacroDroid or the `MAKE_WEBHOOK_URL` secret.
4. In the "Token valid" filter, replace `YOUR_SECRET_TOKEN` with your own token.
5. Point the Google Sheets modules at your copy of the spreadsheet (see spend-tracker-fake-data.xlsx).
