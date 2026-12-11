# Shared Expense Tracker for Co-Parents – Idea Brief

2026-11-30 · Priyansh Nama

Source: https://claude.ai/artifact/DWoYtvZqxcbkU33BueSANR

## The idea

A simple Android app where separated parents log shared child expenses, attach receipts, split them by an agreed percentage, and keep a record that neither parent can secretly change. It does one job well and costs far less than existing co-parenting apps, which bundle messaging, calendars and calls at $72–216 a year.

The goal is a side income of at least ₹5,000 a month, roughly 15–20 paying subscribers at $3–4 a month.

## The problem

Separated parents share costs like school fees, medical bills, clothes and activities, usually split by a court order or agreement such as 50/50, 60/40 or 70/30. Today they track this over texts, emails and spreadsheets, which leads to lost receipts, disputes over who paid what, and arguments that end up in front of lawyers.

The target users are separated or divorced parents, mainly in the US, UK, Canada and Australia, where co-parenting apps are common and people pay for software.

## Why not just use Splitwise

Cooperative parents may well use Splitwise, but parents in tense separations need things it doesn't offer:

- **A record no one can quietly change.** In Splitwise, groups have no admins, so anyone can edit or delete an expense ([Money Crashers](https://www.moneycrashers.com/splitwise-review/)).
- **Proof, not just a balance.** Co-parenting apps permanently log every expense, and a refused request stays in the record marked "refused" ([OurFamilyWizard](https://ourfamilywizard.com/node/12904)).
- **Court acceptance.** OurFamilyWizard, TalkingParents and AppClose offer tamper-proof records accepted as evidence, and courts often order parents to use them ([divorce.law](https://divorce.law/guides/co-parenting-apps-tools/utah/)).
- **Uneven, court-ordered splits** like 60/40 or 70/30, organised around child expense categories.
- **A neutral, formal channel** so each expense doesn't turn into a personal argument.

## Market and competitors

The market is real but modest: the top co-parenting apps each have 500,000 to 1 million+ Android installs, mostly in the US. Free options are disappearing, which pushes parents toward paid plans.

| App | Price | Android installs | Notes |
| --- | --- | --- | --- |
| [OurFamilyWizard](https://divorce.law/guides/co-parenting-apps-tools/massachusetts/) | $150–216/year per parent | 500,000+ ([AppBrain](https://www.appbrain.com/dev/OurFamilyWizard%2C+LLC/)) | Most court-ordered; full suite |
| [TalkingParents](https://farzadlaw.com/ourfamilywizard-versus-talkingparents) | $9.99–24.99/month | Not checked | Ended its free tier on 1 Jan 2026 |
| [AppClose](https://divorce.law/guides/co-parenting-apps-tools/massachusetts/) | About $108/year | 1 million+ | Ended its free tier on 1 Jan 2026 |
| [DComply](https://savvyladies.org/education/expense-sharing-apps-for-divorced-parents) | $2.99–5.99/month | Not checked | Expense-only; closest direct competitor |
| [Splitwise](https://www.moneycrashers.com/splitwise-review/) | Free (4 expenses/day) or Pro | Not checked | General splitting, not built for co-parents |

Prices are from third-party guides published in 2026 and should be confirmed on each app's own site.

## What users complain about

Review summaries of OurFamilyWizard on Google Play point to price and reliability as the main gaps ([Chrome-Stats](https://chrome-stats.com/d/com.ourfamilywizard)):

- Expensive annual subscription that feels like poor value
- Billing and refund problems, weak customer support
- Login, sign-up and video-call reliability issues
- Clunky interface and missing notifications

For couples and roommates, Splitwise users complain about the free daily expense limit, ads, and Venmo settling not working on Android since July 2026 ([Money Crashers](https://www.moneycrashers.com/splitwise-review/)).

## V1 scope (bare minimum)

V1 answers one question: will separated parents pay for an expense record that can't be secretly changed? Anything that doesn't help answer it waits.

1. Sign up and create a family: parent name, children's names, split percentage (50/50, 60/40 or custom)
2. Add an expense: amount, date, child, category from a short fixed list, receipt photo
3. Permanent history: no edits or deletes; mistakes are fixed with a correction entry and the original stays visible
4. Running balance of who owes whom, based on the split
5. Invite the other parent by link; they can approve, dispute with a reason, or mark as paid
6. PDF export of all expenses, receipts and the full timestamped history
7. Paywall on the PDF export; logging stays free

**Key decision:** the app must work even if the other parent never joins. A parent logging alone still gets a timestamped, unchangeable record and a PDF.

**Cut from v1:** extra notifications, multiple currencies, custom categories, recurring expenses, reminders, charts, in-app payments, messaging, calendar, iPhone version, dark mode, onboarding tours.

**Planned stack (when building):** Flutter app; Supabase (Postgres, auth, receipt storage). Expenses are never updated or deleted: every change is a new row in an append-only events table, and row-level security blocks UPDATE and DELETE.

## Later: couples and live-in partners

The same ledger can serve married couples, live-in partners, people in open relationships and flatmates who share rent and bills. This market is much larger but crowded with free apps like Splitwise, Honeydue, Spendee and Tricount, so it comes second.

The couples version would drop the court-focused features and add recurring rent and bills, no daily limits, and a private mode for personal spending. It could be a mode inside the same app or a separate listing; separate listings must be clearly different, because Google Play penalises near-duplicate apps.

## Revenue model

Reading history and the balance, and approving or disputing, are always free, and the invited parent is never required to pay. People will not subscribe just for a PDF (a screenshot is free), so the paid product is a **signed record**: the PDF carries a cryptographic signature over the ledger's fingerprint and a public page anyone can use to check it, which a screenshot cannot offer. Pro belongs to the family and either parent can buy it.

| Plan | Price | What you get |
| --- | --- | --- |
| Free | $0 | One child, 5 receipt photos a month (both parents together), full history, balance, approve and dispute |
| Pro | $3.99/month or $29.99/year | Unlimited receipts, signed record, search, new recurring reminders, custom categories, more children |

Each family gets one 7-day Pro trial. There is no single-export purchase. Google takes 15% on subscriptions. ₹5,000 a month (about $60) needs roughly 18 monthly Pro subscribers or about 28 yearly ones; exchange rates and taxes will shift this slightly.

Possible later stream: a paid view for lawyers and mediators to see a client's record.

A new personal Play Console account must run a closed test with 12 testers for 14 days before launch ([Google](https://support.google.com/googleplay/android-developer/answer/14151465)).

## Validation before building

Before writing app code, a landing page and short survey test whether parents act, not just say they'd pay. Pass or fail is measured on behaviour: emails left, prices clicked, and current paid-app use.

**Survey questions (4–5, about real behaviour):**

- How do you track shared child expenses today?
- When was the last disagreement about an expense, and what happened?
- Do you currently pay for a co-parenting app? Which one?
- Would your ex use an app, or would you be logging alone?
- Which price option suits you best?

**Getting real parents to the page:**

- Reddit (r/coparenting, r/Divorce) and Facebook co-parenting groups: ask about the pain, follow each group's self-promotion rules
- A small Google Ads test of about $50–100 on terms like "co-parenting expense app" in the US and UK; Keyword Planner also gives real search volume
- The lawyer friend sharing it with clients or colleagues

**Pass criteria (decided in advance):** out of about 300 visitors in 2–3 weeks, at least 10% leave an email, at least 20 click a price, and some respondents already pay for OurFamilyWizard or AppClose. If not met, rethink before building.

## Landing page brief

- **Domain:** fairtrail.ganax.app (locked). ganax.app is the studio domain, already on Cloudflare; each future app gets its own subdomain. App name: Fairtrail; Play developer name: Ganax
- **Hosting:** a static page; Cloudflare Pages fits if the domain is already there
- **Content:** a headline about the pain (e.g. "Stop arguing about who paid for what"), 3–4 lines on how it works, the pricing table shown openly, and a "Get early access" button
- **Button flow:** opens the short survey and asks for an email
- **Tracking:** count visitors, price clicks, email sign-ups and survey completions, to judge the pass criteria
- **Wording:** avoid "court-approved" or "admissible" until the lawyer confirms what's safe

## Next steps

- [ ] Create the fairtrail GitHub repo and connect it to Cloudflare Pages on fairtrail.ganax.app
- [ ] Build and publish the landing page with survey and email capture
- [ ] Meet the lawyer friend with this brief
- [ ] Register a Google Play developer account ($25 one-time)
- [ ] Start lining up 12 Android testers, ideally including separated parents
- [ ] Drive traffic and judge against the pass criteria

## Questions for the lawyer

- [ ] Do separated parents' disputes over shared child expenses actually reach lawyers and courts often? How are they handled today?
- [ ] What makes an expense record believable to a court or mediator: timestamps, edit history, receipts, approvals?
- [ ] Would lawyers or mediators recommend a simple expense-only app to clients, or do they prefer the full suites?
- [ ] How do Indian family courts and lawyers handle child expense sharing? Is there a market in India too?
- [ ] Legal risks of running this app: privacy of family and children's data, disclaimers, terms of use, liability if records are disputed
- [ ] Should the app avoid calling itself "court-approved" or "admissible", and what wording is safe?

## Open research questions

- [ ] Real Play Store search volume for "co-parenting expenses" and related terms (tools like Sensor Tower or AppTweak)
- [ ] Install counts and recent reviews for TalkingParents, DComply, 2Houses and other expense-focused apps
- [ ] Pricing that separated parents will accept: monthly vs yearly vs one-time
- [ ] Whether both parents must pay, or only the one who sets up the family
- [ ] Which regions to target first: US, UK, Canada or Australia
- [ ] Data privacy rules for storing family and children's financial data in those regions

### Sources

- [Money Crashers – Splitwise review](https://www.moneycrashers.com/splitwise-review/)
- [OurFamilyWizard – expense features](https://ourfamilywizard.com/node/12904)
- [divorce.law – co-parenting apps, Utah](https://divorce.law/guides/co-parenting-apps-tools/utah/)
- [divorce.law – co-parenting apps, Massachusetts](https://divorce.law/guides/co-parenting-apps-tools/massachusetts/)
- [Farzad Law – OurFamilyWizard vs TalkingParents](https://farzadlaw.com/ourfamilywizard-versus-talkingparents)
- [Savvy Ladies – expense-sharing apps for divorced parents](https://savvyladies.org/education/expense-sharing-apps-for-divorced-parents)
- [AppBrain – OurFamilyWizard installs](https://www.appbrain.com/dev/OurFamilyWizard%2C+LLC/)
- [Chrome-Stats – OurFamilyWizard review summary](https://chrome-stats.com/d/com.ourfamilywizard)
- [Google Play Console Help – testing requirements](https://support.google.com/googleplay/android-developer/answer/14151465)
