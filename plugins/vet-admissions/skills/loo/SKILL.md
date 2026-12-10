---
name: loo
description: Write a compliant Letter of Offer and Written Agreement (LOO) for an international student at either trading name of Bush Tukka Pty Ltd (RTO 45797, CRICOS 03978F): Adelaide Construction Institute (constructionadelaide.sa.edu.au) or Adelaide Culinary Institute (culinaryadelaide.sa.edu.au), meeting the Standards for RTOs 2025 and the CRICOS requirements (ESOS Act 2000, National Code 2018). Reads the student's application for enrolment, online (ACI Forms PDF) or paper (scan, photo or Word), checks it for enrolment and visa risks, asks which qualification, the start date and the course fee breakdown, checks the course details on the college website, and fills that college's template (construction in navy, culinary in a light orange theme with food photos) - date of issue, student personal details, training product dates, orientation date, a tuition / materials / non-refundable administration fee breakdown, a monthly payment plan (5 or 10 instalments on the 1st of each month after the start date), course details and units, and the printed student name - with no credit card option. Blocks issue on a gate that reads the finished letter back. Also writes a domestic-student Letter of Offer for a short course (first case: ACI Culinary SITSS00069 Food Safety Supervision Skill Set) - no CRICOS, OSHC or visa content, with refund terms from ACI's Fees and Refunds Policy and a full student support section. Use when asked to write, make, prepare, issue or redo a letter of offer, LOO, offer letter, written agreement or conditional offer for a student or applicant, or to turn an application for enrolment into an offer.
---

# LOO — Letter of Offer and Written Agreement

One application in, one checked letter out (.docx and .pdf). Every value in the
letter comes from one file, `offer.json`, which you write only after the user has
answered the questions in step 4. The gate re-derives the dates, fees and
payment plan from `offer.json` and compares them with what the letter says.

**The application form shipped with this skill is an example of the layout
only.** Never copy any applicant's personal details into the skill's files.
Everything personal lives in the working folder for that student.

Files:

| Path | What it is |
|---|---|
| `assets/ACI-Construction-LOO-template.docx` | ACI Construction LOO template (Doc 3922 rev 2.3). Build from a copy, never edit it. |
| `assets/ACI-Culinary-LOO-template.docx` | ACI Culinary template, **derived** from the construction one by `New-CollegeTemplate.ps1`; regenerate it, never hand-edit it |
| `assets/profiles/<id>.json` | One per trading name: trading name, website, template, course list, photo source, tagline, and (culinary) how to derive the template and its colours |
| `assets/photos/<code>.jpg`, `assets/logos/` | Cover photos per course (culinary: food only, cropped 4:3) and the culinary header logo, all from the college websites |
| `scripts/New-CollegeTemplate.ps1` | Builds a college template from the construction one using its profile's `derive` block (text, links, footer properties, logo, colours) |
| `scripts/Read-Application.ps1` | Online application PDF to `application.json`; saves page images for paper forms |
| `scripts/Build-Loo.ps1` | Fills the template from `offer.json` in Word; saves .docx and .pdf |
| `scripts/Test-Loo.ps1` | The gate. Exit 1 = do not issue. |
| `scripts/Build-DomesticLoo.ps1`, `scripts/Test-DomesticLoo.ps1` | Domestic short-course offer: build and gate |
| `scripts/Loo-Word.ps1` | Word helpers shared by both builders (tables, cover, letterhead, spacing, sign boxes, template look) |
| `references/domestic-offer-json.md` | The domestic offer.json schema and where each value comes from |
| `scripts/Render-Pages.ps1` | PDF pages to PNG so you can look at them (no poppler here) |
| `scripts/Loo-Common.ps1` | Date, fee and payment-plan rules shared by build and gate |
| `references/application-checks.md` | What to check in the application, and what each flag means |
| `references/offer-json.md` | The `offer.json` schema, field by field, with where each value comes from |
| `references/compliance.md` | Which part of the letter meets which SRTO 2025 / National Code / ESOS requirement |

This machine has no Python: everything runs in Windows PowerShell 5.1 and Word.
Run the scripts with the PowerShell tool.

## Workflow

### 1. Working folder

Create `<folder of the application>\Letters of Offer\<FAMILY Given> - <ref>\`
(ref = the form's reference, e.g. ACI0002, or `paper` with today's date). All
working files and the finished letter go there.

### 2. Read the application

- **Online** (PDF from "ACI Forms", "Submitted online at
  constructionadelaide.sa.edu.au"):
  `& scripts\Read-Application.ps1 -Path <pdf> -OutDir <working folder>`
  It reports `mode: online` and writes `application.json`: every question label
  with the typed `value`, the `selected` option(s) and all `options`. Ticked
  courses and declarations come out under `selected`.
- **Paper** (scanned PDF, photos, or a Word file): the script reports
  `mode: paper` and saves each embedded page image as `page-image-NN.jpg`. Read
  every page image with the Read tool and key the answers into
  `application.json` using the same labels as the online form (see
  `references/offer-json.md`, "Application labels"). A tick you cannot read
  clearly is a question for the user, not a guess.

### 3. Check the application

Work through `references/application-checks.md` and list every flag with the
evidence (the field and value) in a short table for the user. Flags do not stop
the letter unless the check says **stop**. Do not decide visa matters for the
student: flag them and recommend registered migration advice where the check
says so.

### 4. Ask the user (one AskUserQuestion call, up to four questions)

First settle the **college** from the application (the course ticked, the form's website) and set `offer.json` `college` to `ACI Construction` or `ACI Culinary`; both are Bush Tukka Pty Ltd, so the entity, RTO, CRICOS, bank and terms are the same, and the profile supplies the rest. Ask only if the form does not make it clear.

1. **Which qualification?** Options: the course(s) ticked on the application,
   then the other ACI CRICOS courses. ACI Construction's CRICOS courses (check
   the website's course list for changes):
   CPC20220 Cert II Construction Pathways (119202B), CPC31020 Cert III Solid
   Plastering (119200D), CPC40120 Cert IV Building and Construction (119199C),
   CPC50220 Diploma of Building and Construction (Building) (119198D), MSF30322
   Cert III Cabinet Making and Timber Technology (119201C). CPCWHS1001 White
   Card is not a student-visa course and never gets a LOO.
   ACI Culinary's CRICOS courses (culinaryadelaide.sa.edu.au/courses/): SIT20421 Cert II in Cookery (109929A, 24 weeks), SIT30821 Cert III in Commercial Cookery (109918D, 52 weeks), SIT40521 Cert IV in Kitchen Management (109618E, 30 weeks after SIT30821 at ACI), SIT50422 Diploma of Hospitality Management (113200H, 30 weeks after SIT40521 at ACI). Culinary fees are on one page, culinaryadelaide.sa.edu.au/fees/ (application $300 and administration $500 = the non-refundable $800; materials = learning resources + training consumables + uniform/toolkit). The Cert IV and Diploma course pages list only the units studied at ACI, not the whole qualification: take the full packaging from the TAS registry or training.gov.au, mark the units credited from the lower course, and tell the user.
2. **Course start date?** Default: the application's "When would you like to
   start?". If that is less than 14 days after today, or is not a real intake,
   say so in the question and offer the next intake date the user gives you.
   The default course end date is start + duration in weeks x 7 days.
3. **Confirm the course fee breakdown, and ask whether a further negotiated
   price applies.** The default is the price list in force on the **date of issue**,
   held per course in the profile (`courses[].fees.promotional` / `.standard`):
   - **Promotional** (BT 2026 course price list, user 30 Oct 2026): every letter
     issued on or before **30/12/2026** (`promotion.validTo`). Admin fee $300; initial
     payment $1,500 = $300 + $500 tuition deposit + $700 materials deposit.
   - **Construction 2027** (user approved 27 Nov 2026, `priceLists` in the profile) for
     all five courses: `early2027` = the 2026 promotion for letters issued 31/12/2026
     to 31/03/2027, then `list2027` = promotion + $1,000 tuition from 01/04/2027.
     CPC20220 9,000 / 10,000; CPC31020 13,500 / 14,500; CPC40120 11,000 / 12,000;
     CPC50220 20,500 / 21,500; MSF30322 24,000 / 25,000. Same $300 admin and $1,500
     initial payment. Package CPC31020 + CPC40120
     = $1,000 off the CPC40120 tuition (early $23,500, list $25,500): enter it as
     negotiated with the note "2027 package price, approved 27 Nov 2026".
   - **Standard** (the website fees): letters issued after the price lists run out, or a
     course with no entry. Admin fee $800 ($300 application + $500 administration);
     initial payment $1,500 = $800 + $500 + $200.
   Show the three lines - **tuition fee**, **materials fee** (itemised) and
   **non-refundable administration fee** - the total and the initial payment, then
   ask. Options: "Promotional fees (Recommended)" (or "Standard fees" after
   30/12/2026) and "Negotiated fees or initial payment". **Always ask**, even while
   the promotion runs: the user may have agreed a further negotiated price. The
   initial payment is **never more than $1,500** (user rule). In a package only the
   first course's initial payment is due with acceptance; each later course's is due
   14 days before it starts. When the user picks negotiated, ask for the agreed
   amounts (tuition, each materials item, administration fee, tuition deposit,
   materials deposit) and who agreed them, write them into `offer.json` and set
   `feeBasis: "negotiated"` with a `negotiationNote`. For the default, leave `fees`
   and `initialPayment` out of `offer.json` and `feeBasis` blank: the build and gate
   fill them from the profile, and the gate fails a promotional or standard letter
   whose figures differ from the profile or whose basis is not the one in force on
   the date of issue. Never change a listed figure without the user's answer.
4. Only when a course is longer than 26 weeks but shorter than 52 weeks and its
   profile entry has no `instalments`: **how many instalments?** (no house rule
   for that length). Culinary SIT40521 and SIT50422 at 30 weeks with advanced
   standing take 5 (user, 29 Oct 2026), so do not ask for those.

Never assume a fee. The letter is a binding written agreement.

### 5. Check the course details on the website

WebFetch the course page (links from https://constructionadelaide.sa.edu.au/courses/)
and take: CRICOS code, duration and breaks, timetable, delivery mode, locations,
the full unit list with codes, titles and core/elective, assessment methods,
work placement, licensing notes, description and career outcomes. Where the page
is silent, keep the template's wording and tell the user which rows came from
the template. AQF level follows the qualification (Certificate II = Level 2,
III = 3, IV = 4, Diploma = 5). If the website's units differ from training.gov.au
packaging rules, flag it; do not fix it silently.

### 6. Write offer.json

Follow `references/offer-json.md`. Dates are `dd/MM/yyyy` strings. Rules:

- **Date of issue** (page 1) = today. Offer valid 28 calendar days.
- **Student details** (page 4) from the application. Residential address = the
  Australian address when the student is in Australia, else the home address.
  Agent "Not applicable (direct application)" when none.
- **Course start date** = the confirmed start date; **course end date** =
  start + weeks x 7 days unless the user gives another (set `endDateOverride`).
- **Orientation date** (page 5) = the first day of training (the start date).
  Default Course Start Date = start date; Expected Course End Date = end date.
- **Fees**: tuition, itemised materials, non-refundable administration fee, as
  confirmed: the price list in force on the date of issue by default (promotional
  to 30/12/2026; construction then early2027 to 31/03/2027 and list2027; otherwise
  standard), negotiated only when the user said so. A
  negotiated initial payment still may not take more than 50 per cent of
  tuition before the start (ESOS Act s27) unless the student chose to pay more
  (`studentChoseToPayMore`). The payment plan spreads whatever balance is left
  after the initial payment, so it follows any negotiated figure automatically.
- **Initial payment cap**: the payment due with acceptance is at most $1,500 (`$INITIAL_CAP` in Loo-Common); the gate fails anything above it, negotiated or not.
- **Advanced standing** (culinary): SIT40521 is offered after SIT30821 and SIT50422 after SIT40521, with credit for the shared units (30 weeks each). The earlier course must come earlier in the same package, or be recorded as completed in `courses[].advancedStanding.evidence`; the build adds an "Advanced Standing" row under Duration and marks `credited` units "- credit"; the gate fails a Cert IV or Diploma offered without it. 30 weeks sits between the 5- and 10-instalment rules, so ask the user how many instalments until they set a rule.
- **College emails**, both brands: only info@culinaryadelaide.sa.edu.au and admissions@culinaryadelaide.sa.edu.au (gate-checked).
- **Payment plan**: balance after the initial payment, in equal monthly
  instalments on the 1st of each month starting on the 1st of the month after
  the start date. 5 instalments for a course of 6 months (26 weeks) or less, 10
  for 52 weeks or more. Leave `instalments` at 0 to apply the rule.
- **No credit card** payment option and no surcharge anywhere.
- **QR code** on the cover opens the course page in `courses[].url` (default `<siteRoot>/course/<code>-<title slug>/`). The build refuses to run unless that page opens and names the course code (`-SkipUrlCheck` only when offline), and the gate checks each QR code points at a course in the letter.
- **Printed student name** (Offer Acknowledgement, template page 10, and Part K
  Student Declaration, template page 23) = given names + family name.

### 7. Build, gate, look

```
& scripts\Build-Loo.ps1 -Offer <working>\offer.json -OutDir <working>
& scripts\Test-Loo.ps1 -Docx <the .docx> -Offer <working>\offer.json
& scripts\Render-Pages.ps1 -Pdf <the .pdf> -OutDir <working>\pages -Pages 1,4,5,6,7,8,9,10
```

Close any Word window that has the letter open first (the build saves in Word).
Read the rendered pages with the Read tool: page 1 date, page 4 details and
Training Product, page 5 orientation, fees, payment plan, course details, the
name pages. Page numbers shift: the cover and summary add pages at the front,
the fee tables grow and the duplicated J5/J6 page goes, so the acknowledgement
lands near page 10 and Part K near page 23. The gate reports the actual pages.
For a whole-document look, render every page and tile them onto contact sheets
(System.Drawing) rather than reading 24 pages one by one.

A gate FAIL means do not issue. Fix `offer.json` (or, for "start date leaves
time", get the user's decision and set `startDateAccepted: true`) and rebuild.
Run the gate once after the fix; if the same check fails twice, stop and tell
the user what it says.

### 8. Deliver

Give the user the .docx and .pdf paths, the gate result, and the application
flags. Do not email the letter to the student or agent without the user's
explicit yes. The letter is signed by ACI (Part L) only after the user checks
it.

## Domestic short courses

Use this when the applicant is a domestic student (the domestic application,
culinaryadelaide.sa.edu.au/apply-domestic; residency is citizen, permanent
resident, New Zealand citizen or a visa that is not a student visa) and the course
is a short course marked `domestic` in the profile (now: ACI Culinary
SITSS00069 Food Safety Supervision Skill Set, units SITXFSA005 and SITXFSA006,
Statement of Attainment; standard $250, 2 Friday training days face to face at
Grenfell Street, paid in full before the course starts; the student completes the
assessment in the LMS, the coursework is assessed, feedback is given and the
Statement of Attainment is issued once competency is achieved; and ACI Construction
CPCWHS1001 White Card, standard $80, 1 day face to face 9:00 AM to 5:00 PM at
Grenfell Street on no set weekday, ACI issuing the Statement of Attainment and
the White Card on successful completion; user, 29 Oct 2026). Each course's
attendance and conduct lines are its profile `standard.attendance` and
`standard.conduct`. A domestic letter carries **no CRICOS
information** (the footer's CRICOS code is removed too), no OSHC, visa, ESOS or
TPS content.

1. Read the application and run the domestic checks: USI (or ACI to create it,
   with the ID type), under 18 (parent or guardian consent needed), support
   needs and LLN self-ratings, who pays the fee (employer invoice), credit/RPL.
2. Ask the user (one call): the training days and times for this booking, and
   whether the standard fee applies (or the negotiated amount). Ask for
   assessment, entry requirements and what to bring only if they are not already
   known for the course; never invent them.
3. Write `offer.json` per `references/domestic-offer-json.md`, then:
   `& scripts\Build-DomesticLoo.ps1 -Offer <offer.json> -OutDir <working folder>`
   `& scripts\Test-DomesticLoo.ps1 -Docx <the .docx> -Offer <offer.json>`
4. The letter (about 6 pages): cover (food-safety photo, at a glance, QR to the
   short-courses page, contacts), offer header without CRICOS, the letter and
   next steps, Part A Your Details, Part B Your Course (units, training days),
   Part C Fees and Payment (bank details read from the template, GST-free,
   fee-for-service, never more than $1,500 in advance), Part D Cancellations and
   Refunds (ACI Fees and Refunds Policy, Doc 4389: 80% if cancelled 28+ days
   before, 50% if 27 days or less, none after the start, full refund if ACI
   cancels, refunds paid within 14 days), **Part E Student Support** (ACI office
   and Student Support Officer, LLN and Reading Writing Hotline, reasonable
   adjustment, RPL, accessibility, and the crisis lines from the website's
   student support page), Part F Your Rights (complaints and appeals with
   timeframes, independent review, external bodies, USI, attendance and
   re-assessment, privacy and the NCVER notice read from the template), Part G
   Acceptance (student, parent or guardian if under 18, and ACI).
5. The Student Support Officer is named by role only and reached through the
   ACI office: the user's rule allows only info@ and admissions@ mailboxes in a
   letter, so the officer's own email is not printed.
6. Open point: the domestic letter carries the international template's
   controlled-document footer (Doc # 3922) until the DMS issues its own number.
## College profiles

Both colleges are trading names of Bush Tukka Pty Ltd, so they share one
written agreement. `offer.json` `college` picks the profile in
`assets/profiles/`; the build and gate take the trading name, website, template,
photos and tagline from it, and the gate fails a letter that names the other
college (the construction template's joint "T/A Adelaide Culinary Institute,
Adelaide Construction Institute" return line and the shared admissions@ / info@
mailboxes are allowed).

**ACI Culinary, as the user set it on 28 Oct 2026:**
- Cover photos show **food only, no people**, centre-cropped to 4:3:
  SIT20421 knife skills (diced vegetables), SIT30821 plated main, SIT40521 buffet
  service, SIT50422 a plated dish (its own course photo shows a function crowd).
  The source photo per course is recorded in the profile (`courses[].photo`).
- **Light orange theme**, not navy and not bold: bands #F9A85F with dark brown
  text, rows #FFF3E6, rules #F6D3B6, headings and labels dark rust #8A3A14,
  Training Product highlight #F38B5E, signing boxes pale yellow #FFF4CC. QR codes
  print in the dark label colour so they scan.
- The template is generated, not edited: change `derive` in
  `aci-culinary.json`, then run `scripts\New-CollegeTemplate.ps1 -College aci-culinary`.
  It maps text and fill colours separately, finishes with a raw-XML pass that
  also drops theme-colour links on recoloured fills, and fails if any heading
  picks up the template's hidden outline numbering or any source colour is left.
  Wait a few seconds after it finishes before building: Word can still hold the file.
- Open points for the user: the culinary template still carries the construction
  document number (Doc # 3922) until the DMS issues its own; admin@ and privacy@
  culinaryadelaide.sa.edu.au were derived from the construction addresses; the
  tagline "Train. Build. Succeed" was dropped and "Committed to Excellence in
  Training and VET Compliance" kept.

## What the build changes in the template

**Cover page (page 1), in the template's own look only:** the user rejected a
website-style cover (tiles, step strip, orange capitals, tagline) as looking
AI-generated and out of step with the rest of the letter. The cover uses only
what the template uses: Arial at the template sizes, the template navy
(#1F4E79) banner with the letter title, course, CRICOS, weeks, "Prepared for",
date of issue and reference beside the course photo, then YOUR OFFER AT A
GLANCE and a VIEW YOUR COURSE ONLINE table (QR code per course, Word's own
DISPLAYBARCODE field, colour given as 0xBBGGRR) in the same table style as
every other table, then CONTACT ADELAIDE CONSTRUCTION INSTITUTE (phone, mobile, both emails, website, campus and workshop, all read from the template text). The offer header starts page 2 with nothing above it, balanced (institute name first, one smaller size for the legal and contact lines, tagline, title), and its two inner headings ("Written Agreement Between...", "Instructions to Student") in the Heading 2 look; YOUR NEXT STEPS follows. Part H is kept on one page by tightening its padding; only if that fails is the RPL row dropped (Part B still names the fee).
The gate fails a cover that uses any font other than Arial. Course photos are
cached in `assets/photos/<code>.jpg`, downloaded from the website's
`/wp-content/plugins/aci-site/assets/photos/<code>.jpg`; a new course needs its
photo downloaded there (or `courses[].image` set). `courses[].url` defaults to
`/course/<code>-<title slug>/`; check it opens before building.

**Highlights, in the template's own orange:** the Training Product table has the
orange band of WRITTEN AGREEMENT as its title, a pale orange body and an orange
frame. Every empty Signature / Date box (OSHC consent, Offer Acknowledgement,
Part K, Part L; 8 boxes) gets the pale orange of the Important box with an
orange frame and orange label. Do not add row height: the template's padding
already gives room, and more pushes Part L onto a 25th page.
**Spacing and page flow:** one spacing scale for every paragraph outside tables
(Heading 1 16/6 pt, Heading 2 10/4, body 0/4, lists 0/2), stacked blank
paragraphs removed, six template page breaks that only suited the old page fit
removed (the ones opening the letter, fees, course details, how to accept, the
Written Agreement, Parts D, I and K and the NCVER notice stay), and no table row
or title band is left split across a page. Text that introduces a table stays on its page (Payment Details with Payment Options).

**Layout for the student (added 28 Oct 2026, nothing removed):** the cover carries YOUR OFFER AT A GLANCE (course, dates, total
fees and split, instalments, orientation, amount due with acceptance, accept-by
date) and YOUR NEXT STEPS (read, sign, return, pay, attend orientation). When
the course starts inside the 28-day validity, both say to return the letter
before the start date. Every table the build adds copies the template's own
look, read from STUDENT PERSONAL DETAILS (navy title band, banded rows, light
blue rules, navy labels, same width and left edge). Fees are short label/amount
tables per course instead of a nine-column grid; the payment schedule drops the
Course column for a single course. Short tables never split across a page.
The gate checks the summary against the fee and plan tables.

**NCVER privacy declaration (user, 27 Nov 2026):** a page of its own just before
Part K, "Privacy Declaration - NCVER", in the user's wording, citing the NVETR (Data
Provision Requirements) Instrument 2020 (the user's text said 2012; changed on their
yes), with the letter's own trading name, and an APPLICANT PRIVACY DECLARATION
table (name, signature, date). Next steps step 2 names it; the gate checks it.
With three or more courses the cover shows each course's fee total only and one
courses-page link under the QR codes, so it stays on one page.

Besides the student's values, every letter gets these template fixes:
the two embedded Excel objects (Training Product and Fees, whose pictures go
stale) become Word tables; the Credit Card payment row and the Part H credit
card surcharge row are removed; "Standards for RTOs 2015" becomes 2025; the
duplicated J5/J6 privacy page is removed; a USI row and an OSHC row are added to
Student Personal Details (A3 says the USI is recorded there); the refund
table names the confirmed non-refundable administration fee; "calender" and
"his or her" are corrected. Every multi-column table's column widths are then
balanced to its words (`Set-BalancedTables`): labels, codes, dates and amounts
never wrap, headings wrap only when there is no room, and the spare width goes
to the description or value column (user, 29 Oct 2026). If the template is revised, check these still
match before relying on the build.

**Document control (footer).** Each ACI Construction letter is its own NovaCore
controlled document. The profile's `docControl` block (`assets/profiles/aci-construction.json`)
holds the number, revision, revision/approved date, next review and creator for each
course, and for each package keyed `CODE+CODE` in course order. The build writes them
into the footer's document properties; the gate fails a footer that does not show the
recorded number and revision. Recorded by the user, 29 Oct 2026 (all revised and
approved 29 Oct 2026, next review 29 Oct 2028, created by RTOADM):

| Letter | Doc # | Rev |
|---|---|---|
| CPC20220 Cert II Construction Pathways | 4434 | 1.0 |
| CPC31020 Cert III Solid Plastering | 4435 | 1.0 |
| CPC40120 Cert IV Building and Construction | 4436 | 1.0 |
| CPC50220 Diploma of Building and Construction | 4437 | 1.0 |
| MSF30322 Cert III Cabinet Making and Timber Technology | 4438 | 1.0 |
| Package CPC31020 + CPC40120 | 4439 | 1.0 |
| Package CPC31020 + CPC50220 | 4440 | 1.0 |
| CPCWHS1001 White Card (domestic; no CRICOS shown) | 4441 | 1.1 |

A construction course or package without an entry stops the build: ask the user for
its NovaCore number and add it to `docControl`. When NovaCore issues a new revision,
update the entry. ACI Culinary keeps no register yet, so its letters still show the
template's Doc # 3922.

## MVC (Meridian Vocational College) letters

MVC is a separate RTO and CRICOS provider (Golden Wattle Group Pty Ltd T/A Meridian
Vocational College, RTO 45039, CRICOS 03551M, www.mvc.edu.au). Its letters are built by
`scripts/Build-MvcLoo.ps1` and gated by `scripts/Test-MvcLoo.ps1`, in the same format as
the ACI letters (user, 29 Oct 2026): a cover page with the course photo
(`assets/photos/mvc/<code>.jpg`, from mvc.edu.au), offer at a glance, QR code and contacts;
the offer header opening page 2; and lettered Part bands A to M. It uses the colours of
MVC's logo: blue #116BB2 bands, a yellow #F9D610 rule under each Part band, orange
#EB8423 signing frames, and grey #6E6D71 notes. MVC's own logo header, watermark and
MVC-CMS footer come from `assets/MVC-LOO-template.docx` (MVC's Doc# 3299). The body is
written fresh each build, so every clause matches the law and MVC's published policies.

- `assets/profiles/mvc.json` holds MVC's details, bank account, and all 8 CRICOS courses
  with units, durations and fees. Fees itemise materials (user, 29 Oct 2026): tuition =
  published total - $250 application fee - materials (cookery and patisserie Cert III
  $3,000; every other course $2,000). Initial payment $1,500 = $250 + $1,250 tuition.
  Instalments follow the ACI rule. offer.json needs only the student, each course's code
  and start date; any course field it gives overrides the profile.
- Refunds follow the ESOS (Calculation of Refund) Instrument 2024 as the user approved:
  visa refused before start = all fees less the smaller of 5% or $500; 85% / 50% of
  tuition paid for written withdrawal 28+ / under 28 days before start; nil after start
  except visa refusal (pro-rata); MVC default within 14 days; refunds within 4 weeks.
- Payment by bank transfer or cash only (no card surcharge from 1 Oct 2026). MVC enrols
  students aged 18 or over only. MVC does not arrange OSHC.
- **No student photos** (user, 30 Oct 2026): the cover photo shows food only. The cached
  `assets/photos/mvc/` files are crops with no people (SIT30821 and SIT40521 from the
  plated-canapes photo, SIT31021 the croquembouche, SIT50422 the food cabinet); BSB50420
  and BSB60420 have no food-only photo, so their cover has no photo. Never add a photo
  showing a person.
- **Applications register:** "MVC Application Register (international)", a Google Sheet
  in the Registers shared drive, folder MVC (id `117GRcnredgXfLqbRPg4qHQCMw_T9mO_aUCnOp_MWcUA`),
  shared with admissions@mvc.edu.au. Add a row for each MVC letter (same 30 columns as ACI's register).
- **MVC's register is separate from ACI's.** `docControl` in `mvc.json` holds MVC-CMS
  numbers; the build stops for a course or package without one. Recorded: Commercial
  Cookery package SIT30821+SIT40521+SIT50422 = Doc# 3299 Ver# 1.3 (01-08-2025, next
  review 01-08-2027).
- MVC's own Refund Policy, Fees and Charges Policy and fees page contradict each other and
  the letter (refund percentages, materials, deposit cap, refund timing): tell the user
  they need correcting.

**Policy wording** (`scripts/Loo-Policy.ps1`, 29 Oct 2026). Parts A1, A2, B (RPL),
E, F, G, H, I and the privacy sections are rewritten to match ACI's published
Student Policies (the same text on both college websites) and National Code
Standard 7 as amended on 2 Oct 2026: the transfer restriction is the first 12
months of the principal course until 30 June 2027, then 6 months. There is no
minimum attendance, progress means competent in at least 50% of a term's units,
reports go to the Department of Education through PRISMS, refunds are paid
within 14 days, and ACI keeps only $300 when a visa applied for outside
Australia is refused (user decision). The letter keeps its own phone numbers
(user decision). The gate fails any letter that still carries the old wording.
When a published policy changes, edit `Loo-Policy.ps1` and rebuild; re-check
the policies at constructionadelaide.sa.edu.au/policies before each template
release.
