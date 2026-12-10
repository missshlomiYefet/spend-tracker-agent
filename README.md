# Spend Tracker Agent

An AI agent that captures each Bit payment from an Android phone, classifies it into one of 10 spending categories with Claude, remembers regularly paid people, and shows everything on a monthly dashboard.

**Live dashboard:** https://missshlomiyefet.github.io/spend-tracker-agent/

## How it works

1. A Bit "transfer completed" notification appears on the phone.
2. MacroDroid (an Android automation app) forwards its text to a Make webhook, with a secret token.
3. Make cleans the text, checks for duplicates, reads the taught rules and matching contact names, and asks Claude Sonnet 5.5 for a category (Claude may search the web for unknown businesses).
4. The payment is saved in Google Sheets, one tab per month.
5. The dashboard (GitHub Pages) reads the sheet and shows a bar chart per category.

**Planned (not built):** a Business Expense Agent on Claude Managed Agents that runs on the last day of each month, finds business expenses (parking near work companies, fuel for the work car), files their receipts and prepares the details for Hilan. See [spec.md](spec.md) section 14.

## Files

| File | What it is |
| --- | --- |
| [spec.md](spec.md) | The full specification |
| [Architecture.md](Architecture.md) | Architecture and flow diagrams |
| [spend-tracker-architecture.drawio](spend-tracker-architecture.drawio) | The same flow as an editable diagram (open with [diagrams.net](https://app.diagrams.net)) |
| [TESTING.md](TESTING.md) | How to send live test payments and what to expect |
| [docs/index.html](docs/index.html) | The dashboard (published with GitHub Pages) |
| [.github/workflows/send-test-payment.yml](.github/workflows/send-test-payment.yml) | Sends a simulated payment to Make from the Actions tab |
| [make/](make/) | The exported Make scenario 1 blueprint (secret token removed) and how to import it |
| [send-test-payment.ps1](send-test-payment.ps1) | The same test sender as a PowerShell script |
| [spend-tracker-fake-data.xlsx](spend-tracker-fake-data.xlsx) | The fake data imported into Google Sheets |

No tokens, keys or webhook URLs are stored in this repository.
