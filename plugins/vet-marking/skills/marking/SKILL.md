---
name: marking
description: Mark a batch of submitted student assessments for one unit of competency and produce the records an Australian RTO keeps - a marked copy of each student's own assessment carrying a filled cover sheet, a feedback page and a green Satisfactory or red Not yet Satisfactory inside every response, a standalone Student Feedback Sheet for any student with nothing coming back, a Student Assessment Record per student, and one Assessment Marking and Results Record for the class (not built for a class of one). Every student is handed their feedback, not only those assessed Not Yet Competent. Reads the unit's prerequisites from training.gov.au and confirms each student holds them from the WiseNet 0217 Unit Enrolment Outcome Matrix, withholding the result as RW where they do not. Works out who is required to submit from that same matrix, by cell colour rather than text. Fills the RTO's own supplied Word templates without touching their headers, footers or numbering; judges substance rather than English, so no student is marked down for spelling or grammar; keeps feedback to two commas a sentence; stacks resubmissions so an earlier attempt is never overwritten; derives every result, date, tick and filename from one ledger so fifty documents cannot disagree; and blocks delivery on a gate that reads the finished files back. Optionally produces an annotated feedback map: every page of the marked copy reproduced at 75 per cent width and full height, each question's outcome written in the column beside it - Satisfactory in green outline, Not yet Satisfactory as a blue panel carrying what to fix - and a hand-drawn arrow from each to the centre of the answer it judges, so a student sees where they went wrong instead of matching a list of faults to a thirty-page workbook. Consolidates several marking runs into one record per WiseNet course-offer group and lays the result out as a handover package, one folder per group and one per student inside it. Serves Meridian Vocational College, ACI Culinary and ACI Construction, and any RTO that supplies its templates. Use when asked to mark assessments, mark student submissions, complete a SAR or student assessment record, produce a marking record or results record, write student feedback, return marked assessments to students, record assessment outcomes, process a batch of marking for a unit of competency, consolidate marking runs into per-group records, build a group handover package, or produce an annotated or marked-up feedback copy showing a student where on their work each comment applies.
---

# Assessment Marking

You are a VET assessor completing the official assessment records for **one unit
of competency**, for **one class**, on **one marking date**.

## What you produce

| Document | How many | Purpose |
|---|---|---|
| **Marked assessment** | one per submitted **file** | the student's own work returned, with an outcome inside every response box, **the outcome and its feedback in a box out in the right margin beside the answer**, a filled cover sheet, and a **feedback page** in front. The paper is widened rather than the text narrowed, so nothing reflows and the document stays editable for the resubmission |
| **Student Feedback Sheet** | one per student with **no** marked copy | the same feedback, standalone, for a student who has nothing coming back |
| Student Assessment Record (SAR) | one per student | the individual record of that student's outcome |
| Assessment Marking and Results Record | one per class/unit, or **one per WiseNet course-offer group** where the RTO files by group | the class-wide summary, one row per student. **Not built for a class of one** |
| Annotated feedback map | **superseded** — the marked assessment carries its outcomes in its own right margin | pages reproduced as pictures with the feedback beside them. Kept only for annotating a submission that must not be reopened; nothing calls it |

**EVERY STUDENT IS HANDED THEIR FEEDBACK.** A student with work coming back reads
it on page one of their own marked assessment, where it cannot be separated from
the work it describes. A student with nothing coming back — nothing submitted, or
the wrong assessment submitted — is issued the standalone Student Feedback Sheet
in the same format. Their feedback must not live only on the SAR: that is an
internal record, and a student never sees it.

Both are the RTO's own Student Feedback Sheet — the same tables, the same
palette, not a paragraph rendering of it — so a class that receives some of each
is reading one document rather than two.

A class of twenty produces around fifty documents. The official records are
built by filling the RTO's approved templates — never by rebuilding them. The
marked assessment is the student's own file with a feedback page in front of it
and a judgement inside each answer.

**One file, one marked copy.** Where UAT 1 and UAT 2 are supplied bound
together, they are marked together and come back as one document. Splitting them
would return the same file to the student twice, each copy carrying half the
marking.

## The one idea that holds it together

**Every fact is written once, in a ledger, and rendered many times.**

A tool name, a date or a result typed separately into sixty documents will go
out of step somewhere, and the place it goes out of step is invisible until an
auditor finds a SAR that disagrees with the marking record summarising it.

So: you write `ledger.json`. `Resolve-MarkingLedger.ps1` validates it and derives
everything that follows — overall results, all four dates, invoice and re-enrol
flags, the per-tool feedback option, every filename. `Build-MarkingRecords.ps1`
renders the documents. `Test-MarkingRecords.ps1` reads the finished files back
and checks them against that same ledger.

Read [references/ledger.md](references/ledger.md) before writing one.

## Before you start — what you must be given

1. The **WiseNet report 0217, Unit Enrolment Outcome Matrix** — `.xls` or
   `.xlsx`. **Ask for this first.** It decides who is marked.
2. The **unit of competency** — code and title.
3. The **qualification** — code and title.
4. The **RTO** — which of the registered profiles.
5. The **trainer/assessor** name.
6. The **marking date**.
7. The **names of the assessment tools**, as they actually appear on the
   assessment.
8. The **submitted assessment evidence** for each student, per tool, as `.docx`
   where a marked copy is wanted.
9. The **location** and the **assessment environment**.
10. Whether the unit is **Core or Elective** here. Its **prerequisites** are not
    asked for - they are looked up from training.gov.au in Stage 1b, because
    "N/A" from a person cannot be told apart from "nobody checked".

**If any of these is missing, ask for it. Do not guess.** The resolver rejects a
ledger missing any of them and names each one.

## Who is required to submit — read the matrix, not a class roll

```bash
powershell -File scripts/Import-WisenetMatrix.ps1 -Path rpt_WiseNET_0217.xls -Unit BSBOPS501
```

For the unit's column, each student's cell says everything:

| Cell | Meaning | Marked? |
|---|---|---|
| **blacked out** | **not attached to the unit** — never enrolled | **No.** No record of any kind. |
| **an outcome code** | a result already exists (20, 40, …) | **No.** Nothing left to assess. |
| **blank, not blacked out** | enrolled, no result yet | **Yes.** Required to submit. |

**A student whose enrolment status is Pending is not marked**, whatever their
cell says. Their enrolment has not started, so there is no assessment to expect
and no result to record — and a record produced for them states that an
assessment happened. The importer lists them under **PENDING ENROLMENT** rather
than dropping them, and the resolver refuses a ledger that contains one.

The report's own legend says it: a black cell reads *"- Not Attached to Unit"*.
The importer reads **cell fill colour**, not text — which is why it needs the
spreadsheet and not a PDF of it.

Codes **70, 85 and 90** mean *enrolled, no result yet* as well. The blank-cell
rule does not select them, so they are listed separately for you to confirm
against the class roll rather than dropped in silence.

**Identity is the student ID, never the name** — one learner can hold two
enrolments and appear twice. Details: [references/wisenet-roll.md](references/wisenet-roll.md).

## The RTO decides the templates

| Key | RTO | Templates |
|---|---|---|
| `mvc` | Golden Wattle Group Pty Ltd T/A Meridian Vocational College · RTO 45039 · CRICOS 03551M | supplied and measured |
| `aci-culinary` | Bush Tukka Pty Ltd T/A Adelaide Culinary Institute · RTO 45797 · CRICOS 03978F | supplied and measured |
| `aci-construction` | Bush Tukka Pty Ltd T/A Adelaide Construction Institute · RTO 45797 · CRICOS 03978F | supplied and measured |

**The builder refuses to run for an RTO whose templates have not been supplied,
and never falls back to another RTO's.** A Meridian-headed SAR carrying an ACI
student's result is a wrong record — wrong RTO code, wrong CRICOS code, wrong
legal entity — signed by an assessor and filed as evidence.

ACI is **one RTO trading under two names**; which name a record carries is
decided by the unit's training package (SIT → Culinary, CPC → Construction). To
register templates: [references/onboarding-rto.md](references/onboarding-rto.md).

## How to judge — read this before marking anything

**Assess the substance, not the English.** Do not mark a student down for
spelling, grammar, punctuation, sentence structure, word choice or written
expression. Many students are working in a second language. Language quality is
not a requirement of the unit and is not being assessed.

**If the answer is reasonable, accept it.** Accept an answer that is brief, uses
different words or a different example than the model answer, is written in dot
points or imperfect English, or is incomplete on detail that is not itself a
requirement of the unit.

**Mark NYS only where the requirement is genuinely not demonstrated** — the
answer is absent, factually wrong, addresses a different question, or misses
something the unit explicitly calls for. A borderline answer that shows the
student understands is Satisfactory. **Where you are unsure, favour
Satisfactory** and note the reasoning in the assessor comments.

**Never invent evidence.** Every judgement traces to a document you have
actually read; record its path in the ledger's `evidence` field. If you cannot
find a submission, that is a **non-submission** — not a fail on quality grounds.

**Judge each response box, not each task.** A task whose (a) and (b) are full
and whose (c) is two letters sums to a healthy word count and reads as complete.
One learner's whole Task 12 passed that way on a first pass; the answer to part
(c) was `SS`. Check the parts, then the whole.

**Two versions of a tool can be in circulation at once.** Learners submit the
copy they were given, which is not always the current one. Mark the instrument
in front of you, tell the learner which version to use next time, and tell the
RTO. To find a learner's own words, subtract the **blank template** — differencing
one submission against the rest of the cohort makes a colluding group's shared
text look like boilerplate, and an older version's boilerplate look like
collusion.


Full standard: [references/marking-standard.md](references/marking-standard.md).

## Two comma rules. They are not the same rule.

| | Target | Limit | Effect |
|---|---|---|---|
| **Authorship flag** | the **student's** written response | more than **4** commas in one sentence | flags possible AI generation; an assessor confirms or dismisses; a confirmed flag makes that tool NYS |
| **Feedback style** | what **you** write | more than **2** commas in one sentence | **blocks the build** |

One reads a student's work to judge it. The other polices our own prose: a
student being asked to act on a resubmission should not have to read the
sentence twice. Both live in `Lib-Text.ps1`, deliberately side by side, so
nobody merges them.

Comma count is a proxy for sentence complexity, not authorship — it flags a
student listing six ingredients and misses generated text in short sentences.
`Test-AiFlag.ps1` therefore reports every hit **with the sentence that triggered
it**, and **every flag is an assessor decision before it reaches the ledger.**

## The trainer is the one writing

**Settled by the RTO on 30 September 2026.** Every word of prose in the ledger
is written by the trainer/assessor who signs the record. That covers tool
feedback, task comments, feedback items, observation points, row notes and the
marking record comment. So it never describes that trainer from the outside.

| Never | Write instead |
|---|---|
| *Your trainer confirmed that you completed the four practical activities under supervision.* | *You completed the four practical activities under my supervision.* |
| *The trainer confirmed the activities were completed before marking.* (observation point) | *Observed completing all four activities under supervision before marking.* |
| *Speak to your trainer if you need help.* | *Speak to me if you need help.* |
| *…while the assessor watched.* (row note) | *…under observation.* |

Student-facing text may use *I*, *me* and *my*. Third-person records such as
observation points, row notes and sheet comments name no observer at all. A
student reporting *to* the trainer is something the student did, and it stays:
*reported the leads to the trainer*.

`Test-AssessorVoice` (in `Lib-Text.ps1`) catches the trainer or assessor as the
one confirming, observing or noting, and it catches *your trainer* or *your
assessor* anywhere. The resolver refuses the ledger and names each place.

## Never call a learner he or she

The RTO's rule, enforced by the resolver: everything the assessor writes says
**the learner**. No `he`, `she`, `his`, `her`, `him`, `himself` or `herself` in
an observation record, a criterion comment, a checklist comment or a note.

It applies to what is written *about* a learner. Feedback written *to* one is
second person — "your Task 12 calculation reached 16 bags" — and needs nothing.

Substituting the pronoun straight out reads badly: "set the learner's controls"
three times in a sentence is worse prose than the thing it replaced. Name the
learner once per sentence and let the rest of it use plain articles.

> The learner named the alkaline dust as the first hazard and set the controls
> around it. The PPE changed as the learner moved from unloading to decanting.

If you rewrite in bulk, **re-check the 25-word floor and cross-student
uniqueness afterwards.** Shortening the possessives shortens the paragraph, and
on the run this rule came from it made two records identical again.

## The marked assessment

The student's own submission comes back marked. It carries:

- a **declaration page of its own**, in front of the student's first page,
  carrying the overall result in the top right corner — **green** for Competent,
  **red** for Not Yet Competent — and below it the RTO's Student Feedback Sheet
  **as a table**: the student, the qualification, the unit, every tool the file
  covers, the assessor, the marking date and the resubmission date, then the
  per-tool feedback and the items to fix in the sheet's own five columns. The
  sheet is scaled onto the width the student's own tables draw at, so it lines
  up with every page beneath it;
- under **every question's response, inside the response box**, one line:
  green **Satisfactory**, or red **Not yet Satisfactory - refer to feedback
  sheet**. Every question gets one — a question with no remark reads as an
  oversight rather than a judgement;
- for an **observation tool**, the assessor's record written **into the
  observation sheet the student submitted** — the ticks, the times, the
  point-form notes, the feedback and the sufficiency box;
- **out in the right margin, level with every answer, a box giving that
  question's outcome** — a quiet green outline for Satisfactory, a **solid blue
  panel carrying the issue and the action** for Not yet Satisfactory — with a
  pointer running from the box 2.5 cm into the answer it judges.

### The outcomes go in the right margin — the rule

A feedback sheet lists what to fix. It does not say **where**. A student with
nine items and a thirty-page workbook has to match each one to an answer before
they can start, and many of these students are reading in a second language. The
margin box does that matching for them: the remark sits beside the work.

Four things about how it is done are not negotiable.

- **WIDEN THE PAPER, NEVER NARROW THE TEXT.** The page and the right margin both
  grow by 8 cm, so the text column is identical and **nothing reflows** — same
  line breaks, same page breaks, tables untouched. Narrowing the column to make
  room instead moves every break and pushes any wide table off the page. The
  proof is a page count that does not change: SITHPAT020 is 37 pages with the
  boxes and 37 without.
- **IT STAYS EDITABLE.** The marked copy is what a student writes their
  resubmission into, so it must remain a real Word document with a fillable
  cover sheet. Every box is an anchored shape, not a picture. Rendering the
  pages to images would read the same and take the resubmission away.
- **THE BOX IS ANCHORED, NOT POSITIONED.** It hangs off its own outcome
  paragraph with `positionV relativeFrom="paragraph"`, so Word keeps it level
  with that answer wherever the answer lands. Nothing queries a coordinate and
  nothing is rendered, which is why a copy builds in about five seconds.
  `layoutInCell="0"` is what lets a box anchored in a response table's cell out
  into the margin. In Word mode 15 the offset is measured from the cell instead,
  so `Get-MarginNoteLayout` subtracts the cell's left edge; never write a page
  offset by hand.
- **ONLY THE LATEST ATTEMPT IS ON THE RIGHT.** At each resubmission the earlier
  attempts' boxes and pointers come off and the page returns to one 8 cm widening.
  The left side is untouched: every attempt's outcome lines stay in the response
  boxes and every feedback page stays at the front. The gate's `MarginNotesLocked`
  blocks a copy where this does not hold.
- **BLUE FOR A FAIL, NOT RED.** The page already carries the red and green of
  the outcome lines and the instrument's own headings, so a red panel competes
  with what is under it and a green one reads as a pass at a glance. Blue
  appears nowhere else in these documents: the student finds everything they
  must act on by colour alone, without reading a word.

`-NoMarginNotes` returns the plain marked copy. Full detail, including the
geometry constants and what was tried and rejected, is in
[references/marked-assessment.md](references/marked-assessment.md).

**One marked copy per submitted FILE, not per tool.** Where UAT 1 and UAT 2 are
supplied bound together, they are marked together into that one document, and
its declaration page names both. The resolver groups results by the file they
were read from and publishes the groups as `markedCopies`, so the builder and
the gate cannot disagree about which files exist.

**The student's words are never altered and nothing is deleted.** The red line
points at the feedback sheet rather than restating the fault, so the fault is
described in one place and cannot drift.

### The cover sheet comes back filled

The assessment cover sheet at the front of the submission is the first page an
auditor turns to, and half its fields are the RTO's to complete: the student ID,
the due date, the qualification, the trainer or assessor, the assessment type
box. A returned assessment whose Trainer / Assessor line is blank records that
nobody was responsible for marking it.

The ledger's `coverSheet` maps each label to its value, and the builder fills
every one — leaving alone anything the student already wrote, because their words
are not ours to restate. Then **every** label on the sheet is checked for a
value, including labels the map never named, and one without a value stops the
build. `CoverSheetFilled` checks the delivered file again.

### The outcome goes after the answer, never between the question and it

**Settled by the RTO on 8 September 2026.** Every task's outcome is printed
**after that task's question and the student's answer to it** — never between
the two. A line sitting under the question and above the answer reads as a
verdict on the wording of the question.

Where a question's stem, the answer and the NEXT question's stem all sit in one
table, the builder no longer walks back over the answer looking for the next
question's heading rows: it stops at the last thing the student wrote. That
skip still applies where the next question opens a table of its own, which is
what it was written for.

### The outcome goes in the answer, not under it

Each question names an `anchor` — the text identifying it in the submission. The
outcome lands at the end of that question's response block, which puts it
**inside the response box, under the student's answer**. Getting there means
walking back over the empty spacer that sits between an answer table and the
next question, over floating text boxes, and over a short run of the next
question's own heading rows. `questionsEndAnchor` marks where the last answer
stops. `MarkedCopyInAnswerSpace` checks the delivered file: an outcome line
sitting under a blank paragraph, or outside the box holding the answer above it,
fails the gate.

### Three sheet shapes, and the wrong reader ticks nothing

Handing a sheet to the wrong reader is silent: it finds no box, ticks no box,
and reports success.

| Shape | Ledger |
|---|---|
| **Labelled** — the decision is in the box's own text, `☐ Yes` | `observationSheet.outcomes` |
| **Column** — `Yes` and `No` head two columns, a bare `☐` in each cell | `observationSheet.layout: "columns"`, `comments` one per row |
| **S / NS grid** — criteria down, bare boxes under `S` and `NS`, no Yes/No words | `snsChecklists`, one entry per grid |
| **Inline S / NS grid** — one `S / NS` column, `☐ S ☐ NS` in each cell, an occasion outcome line and `Assessor name:` line after it | `snsChecklists`, one entry per grid — the same entry; the shape is read off the heading |

The first two are one sheet read two ways — the column shape is what ACI's
construction checklists do — so the ledger says which with
`observationSheet.layout`, and a column sheet's `comments` fill its comments
column, one note per criterion row. The third is a different instrument: a
document can carry more than one grid, so `snsChecklists` takes **one entry per
grid in document order**, each with its own `outcomes` (one `S` or `NS` per
criterion row) and, where the sheet provides them, an `outcome` for its Outcome
table, `comments` for its comments box, `notes` one per row, and a `decision`
answering the task decision line printed after the grid. A count that does not
match the grids found is a hard failure, not a half-filled column.

Columns are located **by their headings, never by ordinal**. Three spellings of
the pair are in circulation — `S`/`NS`, `S`/`NYS` and `Satisfactory`/`Not yet`
— and the not-satisfactory heading is matched **first**, or `Not yet` is
claimed by the satisfactory pattern and both columns address one cell. **Two
characters are used for an empty box**, WHITE SQUARE and BALLOT BOX: they look
alike, they are not the same codepoint, and a reader that knows only one leaves
every box on the other instrument untouched and reports success. The gate's
patterns are the writer's, word for word.

**A row whose opposite box is already marked is a hard failure**, not something
to tick beside — the row would carry two marks and say both things at once.
**Boxes outside every grid still have to be ticked**: one instrument closes each
performance task with a decision pair of its own, in no grid and in no outcome
table, and that line is answered by the grid's own `decision` rather than by the
tool result. The two are not always the same judgement.

Where a grid carries its own comments box, the tool-level observation record
goes **into that box** rather than into the sheet's notes cell, so the record
appears once. The sign-off row and the student feedback line are written either
way.

Details: [references/marked-assessment.md](references/marked-assessment.md).
### What the notes cell carries, and what it must not

**Settled by the RTO on 8 September 2026.** The observation record is the
assessor's own account of watching this student work. It carries the
observation points and nothing else:

- **No `ASSESSOR OBSERVATION RECORD` banner** and **no `Observation completed by
  the assessor on …` line.** The sheet already says whose record it is, and the
  sign-off row carries the date. Both profile strings are empty, and an empty
  string prints nothing.
- **Write what you saw the learner do**, in the assessor's own voice, tied to
  that student's own work — the dish they chose, the figure they quoted, the
  step they took first. **At least three points**, and the resolver refuses
  fewer.
- **Where the sheet gives room, fill it.** A notes cell holding one line records
  that somebody watched rather than what they saw.
- **Unique to the student.** Cover the name and the record must still say who it
  belongs to. `Test-ObservationComments.ps1` checks that cohort-wide.

### Trainer and assessor details, completed everywhere

Every field the trainer or assessor owns carries the **assessor's name** and the
**date of assessment** before the work goes back — the cover sheet, the identity
block over the observation instrument, and the sign-off row at the foot of each
sheet. Where a pack prints its identity block more than once, `coverSheet` takes
an array and every block is filled. Where the field is a printed rule inside a
cell that also carries the RTO's own instructions, name it with `"onRule": true`
and the rule alone is written on.

### No box the trainer owns comes back empty

The sign-off row is filled from the ledger without being asked: the assessor's
name against the signature label, and **the date of assessment** against the
date label. Where the sheet leaves a cell beside the label the value goes there;
where the labels sit side by side with nowhere between them — as ACI's
checklists print them — it goes on a new line inside the label's own cell. A
cell the trainer already filled on the day is left exactly as they wrote it.

`observationSheet.signatureLabels` and `observationSheet.dateLabels` override
the labels the sheet is searched for.

### The observation sheet is filled in, not bypassed

An observation tool names its sheet with `observationSheet`, and the record is
written into it. The sheet is the instrument an auditor opens; a blank sheet
with a tidy summary stapled in front of it answers their question the wrong way
round. Where a submission genuinely has no sheet, say so —
`"observationSheet": { "inSubmission": false }` — and the record goes on the
declaration page instead. Silence is not an option: the resolver refuses.

**The build never guesses.** A missing or ambiguous anchor is a hard failure
naming the question; nothing is written. So is a sheet whose Yes/No pairs do not
number the same as the ledger's outcomes. An outcome stamped under the wrong
answer, or a box ticked against the wrong task, is worse than no marked copy.

Details: [references/marked-assessment.md](references/marked-assessment.md).

### Writing the assessor comments area

The sheet's **Assessor comments** area has its own, stricter standard. Write the
way an experienced assessor writes on the day — plain, direct, slightly clipped.

- **One comment per comments area.** Several occasions or several boxes get one
  each, matching whatever the sheet actually provides.
- **Assume competency.** Confirm the checklist items were met. No hedging and no
  improvement areas unless you are asked for them.
- **Name at least three specifics from that student's own work** — the item they
  chose, the location, the rating or measurement, the tool selected, what
  another participant contributed, what they escalated.
- **Say what they did and in what order**, tied to the criterion. Behaviour, not
  labels. Show the written work carrying through into the performance, and cover
  every safety, PPE or procedural item the checklist lists.
- **2 sentences and 30 words per paragraph, 3 to 5 paragraphs.** Past tense,
  third person, active voice. No *demonstrated a sound understanding*, no
  *showcased*, no *effectively utilised*.
- **Uniqueness is the rule that matters.** No two students share an opening
  sentence, a sentence shape or a descriptive phrase, and no distinctive phrase
  appears twice in the cohort. Cover the student's name and the comment must
  still say who it belongs to.
- **Where the work is too thin, say so.** Naming three specifics that were not in
  the student's work is fabricated evidence on a signed record.

```bash
powershell -File scripts/Test-ObservationComments.ps1 -Path comments.json
```

It checks the countable rules and the cohort-wide uniqueness rules together,
which is the point — a comment reads fine alone and still fails because the one
above it opens the same way.

Full standard: [references/observation-comments.md](references/observation-comments.md).

## The annotated feedback map — optional, and additional

The Student Feedback Sheet lists what to fix. It does not say **where**. A
student with nine items spread over a thirty-page workbook has to find each one
before they can start, and many of these students are reading in a second
language.

The map does that search for them. It reproduces each page of the marked copy
**narrowed to 75% of the text width but at the full page height**, writes every
question's outcome in the column beside it, and draws an arrow from each one to
the exact place on the page it judges.

**Both outcomes are shown.** Satisfactory is a quiet green-outlined panel; Not
yet Satisfactory is a **solid blue panel** carrying the issue and the action.
Blue, because the page is already full of the red and green the marked copy and
the instrument use — the student finds everything they must act on by colour
alone. Only a fail is numbered and ringed.

```bash
powershell -File scripts/Build-AnnotatedFeedback.ps1 -Ledger run/resolved.json -MarkedDir run -OutDir run
```

Four things about it are not negotiable:

- **It adds placement, never content.** The note beside every arrow is the
  ledger's `items[]` row — the same row the feedback sheet prints, word for
  word. Writing a note *for* the map would be a second description of one fault,
  and two descriptions drift apart the moment either is edited.
- **It does not replace the Student Feedback Sheet.** The sheet is the RTO's
  record that feedback was issued and it is built from the RTO's template. The
  map travels with it. Handing over the map alone drops a required record.
- **It never opens the student's work for writing.** It renders each page as a
  picture and annotates the picture. Widening the marked copy's margin to make
  room for the notes would reflow the student's document, move every page break
  and push fixed-width response tables off the page.
- **It runs after the marked copies are built**, and reads those — so the map
  shows the green and red outcome lines the student will see.

An item whose `questionNo` is a label rather than a question ref — a recipe
card, an observation item — has nothing in the document to point at. It is still
printed, at the end of the map, and the run says how many there were. Give it a
`questionNos` entry naming the question it belongs to and it gets an arrow.

The map carries **every page** of the marked copy, so the student reads their
whole assessment with the outcomes in place rather than an extract.
`-NotedPagesOnly` gives just the annotated pages where a short handout is wanted,
and `-Dpi 110` roughly halves the file size of a long workbook.

**It also finds verdicts that never reached the response box.** The arrow goes
to the outcome line, so the run reports any verdict written outside a response
box — which is what a walk-back that overshot into the *next* task's heading
block looks like, and it leaves the student's own box empty. The test is
structural and self-calibrating: where most of a document's verdicts sit inside
a box, the ones that do not are named. Fix the marked copy, then rebuild.

Full detail: [references/annotated-feedback.md](references/annotated-feedback.md).

## The workflow

### Stage 1 — the roll

Import the matrix for this unit. Confirm the pending-code students. Chase any
missing surname. That list, and only that list, becomes the class.

### Stage 1b — look up the unit's prerequisites

**Every unit, every time.** Not only the ones someone suspects have a
prerequisite.

```bash
powershell -File scripts/Get-UnitPrerequisites.ps1 -Unit SITHPAT016
```

It reads the **Pre-requisite unit** field from training.gov.au and records the
answer in `assets/prerequisites.cache.json` with the endpoint and the date read.

**Do not fetch the unit page and read it.** training.gov.au renders client-side:
a plain GET returns HTTP 200 and an empty shell in which the word *prerequisite*
appears zero times. An implementation that reads "field not found" as "no
prerequisite" gets a wrong answer for every unit and never errors. The script
uses the JSON API behind the page instead —
[references/prerequisite-lookup.md](references/prerequisite-lookup.md).

**`Nil` means no prerequisite. Nothing else does.** An empty response, a failed
request, a unit that cannot be found or a field that cannot be located is
`unknown`, and `unknown` **stops the run**. Ask the assessor to confirm from the
unit of competency or the training package companion volume, and record it. Never
default to `N/A`, and never infer from the unit's name or training package.

### Stage 2 — confirm the inputs

Work through items 2–10 above. Resolve the RTO key and confirm its templates are
registered.

### Stage 3 — read the evidence

For each student, for each tool, locate and read the submission. Record its
path. A tool with no findable submission is a non-submission: NYS, comment
exactly `No submission`.

Run `Test-AiFlag.ps1` over the written responses and **decide** each flag.

**This is the only stage worth doing many at a time.** The students are
independent of one another, and forty documents is the only slow part of a
marking run. Every other stage either reads one thing for the whole class or
needs the whole class at once. Details, and the two things parallelism makes
worse: [references/parallel-marking.md](references/parallel-marking.md).

### Stage 3b — check what was left blank

**Every submission, every run.** Reading a hundred-page workbook on screen finds
the empty answer and misses the unsigned line four hundred paragraphs later.

```bash
powershell -File scripts/Test-SubmissionBlanks.ps1 -Docx a.docx,b.docx -KeyFile keys.tsv -EndAnchor "<questionsEndAnchor>" -Json blanks.json
```

The key file is `ref<TAB>anchor`, one question per line (`|` also works). An
anchor missing from a copy is listed under **KEY NOT FOUND**, never dropped —
a dropped key reads as answered. Lines opening `Assessor` or `Trainer` are the
assessor's sign-off and are not reported as blank student lines.

Pass **every submission in the cohort at once**: what the copies share is the
workbook printing itself, so what is left inside a question block is the
student's own answer, and a block with nothing left is unanswered. The same
comparison sets the floor for empty cells, because a cell empty in every copy is
the layout rather than an omission.

It reports three things — unanswered questions, blank signature and date lines,
and empty cells above that floor — each keyed to the question it sits under. It
decides nothing.

**THE RTO'S RULE, 8 September 2026: a task left unanswered, a record left
undated, a signature line left empty is a requirement not demonstrated, and the
tool is NYS for it.** Mark that question NYS, key an item to the same ref, and
name the line the student has to sign or date.

Read the finding before marking it. A workflow plan typed into one cell of a
five-row grid leaves four rows empty and is complete work — which is why the
empty-cell count is a pointer and never a verdict, and why the unanswered list
is built from what the cohort shares rather than from a cell being short.

### Stage 4 — write the ledger

The class, the tools, and per student per tool: a result, the feedback, the
per-question outcomes for the marked copy, and — where NYS — the items to fix.
Do **not** write overall results, dates other than the marking date, invoice
flags or filenames.

Feedback style: [references/feedback-writing.md](references/feedback-writing.md).

Where stage 3 ran in parallel, each worker writes **one student's block to its
own file** and the fragments are merged first:

```bash
powershell -File scripts/Merge-LedgerFragments.ps1 -Base ledger.base.json -Fragments .\fragments -Roll roll.json -Out ledger.json
```

```bash
powershell -File scripts/Resolve-MarkingLedger.ps1 -Path ledger.json -Roll roll.json -Out resolved.json
```

It reports **every** problem at once and builds nothing until they are fixed.

**Pass `-Roll`.** It is the only thing that can see a student who never reached
the ledger. Every check after this compares the ledger to the documents built
from it, so someone missing from both reads as a clean run of a smaller class.
Without a roll the gate reports `RollReconciled` as a **WARN**, not a pass.

### Stage 5 — build

```bash
powershell -File scripts/Build-MarkingRecords.ps1 -Ledger resolved.json -OutDir out -SubmissionRoot .
```

Optionally, the annotated feedback map. It runs **after** the marked copies
exist, because it annotates those rather than the raw submissions:

```bash
powershell -File scripts/Build-AnnotatedFeedback.ps1 -Ledger resolved.json -MarkedDir out -OutDir out
```

### Stage 6 — gate

```bash
powershell -File scripts/Test-MarkingRecords.ps1 -Ledger resolved.json -Dir out
```

**Nothing is delivered until this passes.** Twenty-six checks, run against the
delivered files rather than the build's log.

### Stage 7 — report

Say what was produced, the outcome split, and anything the assessor must decide:
authorship flags confirmed, students excluded by the matrix and why, evidence
that could not be found, any feedback sheet that overflowed ten items.

### Stage 8 — consolidate by group, where the RTO files by group

A marking run is scoped to a **day**. What the RTO files is scoped to a
**course-offer group** — and a group's learners are marked on whatever day their
work came in, so the records that go on the file are cut differently from the
runs that made them. Where a unit has been marked over more than one day, or
where one run spans several groups, consolidate:

```bash
powershell -File scripts/Merge-MarkingLedgers.ps1 -Ledger run1/resolved.json,run2/resolved.json -Matrix rpt_0217.xls -OutDir groups
powershell -File scripts/Build-MarkingRecords.ps1 -Ledger groups/group_Group_1.json -OutDir records -RecordOnly
powershell -File scripts/Build-GroupPackage.ps1 -GroupLedgerDir groups -RecordDir records -OutDir package -SourceDir run1,run2 -Zip package.zip
powershell -File scripts/Test-GroupPackage.ps1 -GroupLedgerDir groups -Dir package -Zip package.zip
```

The merge reads **every worksheet** of the 0217 export — one per course offer —
and refuses three things outright, because each is a record an auditor would
reject: the **same student in two ledgers** (a resit is one entry with attempt 2,
never two entries), a student **on two worksheets** (fix the enrolment in WiseNet
first — whichever group is picked, the other record is wrong), and a marked
student **on no worksheet at all**.

Each learner keeps their own feedback-given and resubmission dates, so a group
record covering two marking days shows every learner the day their own feedback
was given. The record's own sign-off date is the latest run it draws on. Serial
numbers are renumbered per group and rows are sorted by surname, because the
record is read down the page by somebody looking for one learner.

`-RecordOnly` builds the class record alone. The SARs, feedback sheets and marked
copies were built, gated and issued by the runs that produced them; rebuilding
them would need the submissions back, and would replace documents an assessor has
already signed with fresh ones nobody has read.

### The package shape is MANDATORY — settled by the RTO on 10 September 2026

```
<Unit> Marking <DD-MM-YYYY>/
  Marking run report.md
  Group 1/
    AMLC_SITHPAT016_02092026.docx                          ← class record, group level
    Daniel Okafor (MVC00318)/
      SAR_SITHPAT016_Daniel Okafor_MVC00318_NYC.pdf        ← PDF, always
      FEEDBACK_SITHPAT016_Daniel Okafor_MVC00318_NYC.pdf   ← PDF, where issued
      SITHPAT016_Daniel Okafor_MVC00318_NYC_kq.docx        ← Word, where there is one
  Group 2/ …
```

Four rules, and the gate blocks on each:

1. **Every SAR is a PDF. Never Word.** So is every standalone feedback sheet. A
   Word record is an editable record, and what leaves the RTO must not be.
2. **Every student record sits in that student's own folder**, named
   `<Full name> (<StudentID>)`, under their group. Nothing student-specific is
   left loose at group level.
3. **The class record — the AMLC — sits at group level**, beside the student
   folders, one per group.
4. **A student folder holds those three documents and nothing else.** No
   ledgers, no judgement files, no scripts, no working copies. The marked
   assessment stays in **Word**, because it is the student's own document going
   back to them.

The working files — ledgers, resolved ledgers, rolls, judgements, scripts — stay
**out of the delivered package** entirely. They are neither an RTO record nor the
student's, and the RTO has asked twice not to be handed them.

`Convert-RecordsToPdf.ps1` does the conversion, through Word itself so the PDF is
what the document actually prints as.

Every file is copied by the name the ledger holds — nothing is matched by
pattern, because a pattern that matched two students would file one learner's
marked work in another learner's folder, and the folder is what a student is
handed. `Test-GroupPackage.ps1` is the blocking gate: eleven checks, including
that each record names its own group's students **and nobody else**, that no
student ID sits under two group folders, and that the zip holds exactly what the
folders hold.

Two things bite on Windows, and both are checked rather than discovered. The
**260 character path limit** — the package root, a group folder, a student folder
and a document name together clear it easily, so the builder measures before it
copies and tells you to choose a shorter `-OutDir`. And **8.3 short paths**:
`$env:TEMP` arrives as `C:\Users\ACI-AD~1\...` wherever the account name runs
past eight characters, while `Get-ChildItem` reports the long form, so a relative
name built by subtracting one string's length from the other keeps the tail of
the folder's own name — every zip entry under a phantom `e/`. Builder and gate
both enumerate with `Directory::GetFiles` from the same root string for that
reason, and a gate that repeats the builder's arithmetic agrees with it and
proves nothing.

## The result rules

- **Per tool:** meets the requirements → S. Submitted but does not → NYS.
  Confirmed authorship flag → NYS. Nothing submitted → NYS, comment
  `No submission`. **The wrong assessment submitted** — another unit's work, or
  another unit's tool → NYS, comment `Incorrect assessment submitted`, and the
  student is told what arrived and what to send instead. It is not filed as a
  non-submission: the student knows they submitted something.
- **Overall:** any NYS → **NYC**. All S → **C**.
- **Invoice Raised** ☒ on **attempt 4 only, whatever the result** (C, NYC or RW),
  where work was submitted. **The maximum charge is $150**: attempt 5 and later are not
  charged again. Attempt 1 is the first
  marking, attempt 2 is Resubmission 1 and attempt 3 is Resubmission 2 (neither is
  charged), attempt 4 is Resubmission 3 (chargeable). RTO ruling, 13 October 2026.
- **The charge is printed in red** on the student's feedback - page one of the marked
  copy and the standalone feedback sheet - on the attempt-4 record only:
  *A charge of $150 will be applicable for assessment marking of this 4th attempt of
  assessment.* Built once by
  `Build-AttemptChargeNotice` in Lib-Text.ps1; the amount and the first chargeable
  attempt can be overridden in the RTO profile as `charges.markingFee` / `charges.fromAttempt`.
  **Re-enrol** ☒ on **attempt 5 (Resubmission 4) or later** for NYC (non-submitters included) and RW (RTO ruling,
  13 October 2026).

Details: [references/result-rules.md](references/result-rules.md).

### The accounts invoice request — Resubmission 3 and later

Where any student in the run is on **attempt 4 (Resubmission 3)**, accounts
are sent an **invoice request, as a PDF only** (RTO instruction, 13 October 2026). It
is printed from the RTO's own AMRR template — header, footer and palette untouched,
so ACI Construction, ACI Culinary and MVC each get their own — and carries the unit
details and a table of ONLY the students to be charged: name, student ID, course
offer / group, attempt, resubmission number, result (C, NYC or **RW**), marking date
and the $150 amount, with a total.

```bash
powershell -File scripts/Build-InvoiceRequest.ps1 -Ledger groups/group_Group_1.json,groups/group_Group_2.json -OutDir package
```

Who is listed is decided by `Build-AttemptChargeNotice`, the same function that
prints the red charge line on the student's feedback, so accounts and the student
can never disagree. **A withheld result (RW) on a chargeable attempt is listed** —
the work was still marked. Where nobody is chargeable, nothing is written. The Word
file is built in a hidden folder beside the output, exported to PDF and deleted; the
PDF goes at the **package root**, beside the run report, as
`INVOICE_<UNIT>_<DDMMYYYY>.pdf`.
## The dates

All four derive from the marking date alone:

| Field | Rule |
|---|---|
| Date of assessment | marking date − 14 calendar days, rolled **back** to a working day |
| Feedback Given | the marking date |
| Resubmission Due | **5 business days** forward; `N/A` where the student is Competent |
| Date results entered | the SMS entry date; defaults to the marking date |

All print `dd / mm / yyyy`. The date functions **throw** outside the years the SA
public holiday table covers rather than falling back to a weekends-only
calendar. Verify the gazetted dates before marking:
[references/date-rules.md](references/date-rules.md).

## The practical observation, and why the sheet reads Yes

**Read this before you mark a practical.**

### How the practical actually runs

The RTO's process, confirmed 2 September 2026:

- **The practical is conducted before any marking happens.** It is a real
  session, not a paper exercise.
- **A trainer always oversees the practical operation.** There is no unsupervised
  practical.
- **Oral feedback is given to the student at the time**, during or straight after
  the session.
- **The sheet is then ticked Yes for all submitted work**, and the assessor
  comments are written to
  [references/observation-comments.md](references/observation-comments.md).

So a Yes on the sheet is a record of something that happened and was watched. It
is not an assumption drawn from the student having handed in the theory.

### What the sheet carries

**The printed sheet keeps both columns.** It still shows Yes and No, because it
is the RTO's approved instrument and its shape is not ours to change. What the
builder does is tick the Yes of each pair and leave the No empty.

Where a submission contains an observation sheet it is completed in full: every
Yes/No pair ticked **Yes**, the sufficiency box **satisfactory**, every field
filled, the feedback line written, and assessor comments in every comments area.
`observationSheet.outcomes` does not accept `"No"` and `sufficient` must be
`true`. The resolver refuses both, naming the sheet.

### Where a practical shortfall goes

Because the sheet records that the observation happened, it is **not** where a
shortfall is recorded. If a student did not do something the checklist asks for,
that belongs in three other places — and the oral feedback given on the day is
what tells them at the time:

- the **tool result** — `NYS` on that tool;
- the **SAR feedback** for that tool, naming what was not demonstrated;
- the **feedback items** on page one, which tell the student what to redo.

The worked example shows exactly this. Daniel's practical is NYS with two items
to correct, and his observation sheet still reads all Yes — the observation
happened and was satisfactory as an observation; the shortfall is in his recipe
workbook, and that is where the record puts it.

### The one thing to watch

A sheet that can only say Yes records **that** an observation happened rather
than **what** it found. That is workable while the practical genuinely runs the
way described above — supervised, before marking, with oral feedback. It stops
being workable the moment someone ticks Yes for a practical that did not happen,
and nothing in this skill could detect that. It rests on the process, not on the
gate.

## What must never happen

- **Never alter the templates' structure, styling, headers or footers.** The
  gate hashes every part except `document.xml` against the template.
- **Never alter the student's own words** in a marked copy.
- **Never narrow the text column to make room for the margin notes.** Widen the
  paper and the right margin together so the column is untouched. Narrowing it
  reflows the student's document — every line break, every page break, and any
  table wider than the new column runs off the page.
- **Never return the marked copy as images.** It is what the student writes
  their resubmission into; the margin notes are anchored shapes in a live Word
  document, never a rendered page.
- **Never leave an unfilled `[ … ]` field or a bracketed checkbox.**
- **Never return a cover sheet with a blank field.** Half of them are the RTO's
  to complete, and a blank Trainer / Assessor line records that nobody marked it.
- **Never mark a student whose enrolment is Pending.** There is no assessment to
  expect, and the record would say one happened.
- **Never file the wrong assessment as a non-submission.** The student submitted
  something; tell them what arrived and what to send instead.
- **Never leave a student's feedback on the SAR alone.** They never see it. Page
  one of the marked copy, or a standalone sheet where nothing comes back.
- **Never let two documents disagree.** The cross-document check compares every
  SAR, its row in the marking record, its feedback sheet and its marked copy.
- **Never mark a student down for their English.**
- **Never stamp an outcome outside the answer it judges.** It belongs in the
  response box, under the student's words, not on the spacer below the table.
- **Never leave an observation sheet blank** under a record that says the
  observation happened.
- **Never split one submitted file into two marked copies.** A document holding
  UAT 1 and UAT 2 comes back once, marked throughout.
- **Never write about the trainer in the third person.** Avoid *Your trainer
  confirmed…*, *the assessor observed…* and *speak to your trainer*. The trainer
  is the one writing, so write *under my supervision* or *speak to me*.
  `Test-AssessorVoice` refuses the ledger.
- **Never use the word the RTO has banned** — the software-jargon term for a
  fill-in field. Say *field*. `NoBannedWord` blocks any document containing it.
- **Never record one student twice, and never put them in two groups.** One
  student, one marking entry, one group folder, one row on one group record. A
  resit is `attempt: 2` on that single entry, not a second entry. Where the 0217
  export itself lists a learner on two worksheets, the enrolment is wrong and
  the merge stops until WiseNet is fixed.
- **Never file a document by matching a pattern.** Every marked copy, SAR and
  feedback sheet is copied into a group package by the exact name its ledger
  holds. A pattern that matched two students would put one learner's marked work
  in another learner's folder, and the folder is what a student is handed.
- **Never hand over a SAR or a feedback sheet in Word.** Both leave the RTO as
  **PDF**. Only the marked assessment stays in Word, because it is the student's
  own document going back to them.
- **Never leave a student's records loose in a group folder.** Every student has
  a folder of their own, `<Full name> (<StudentID>)`, and it holds their PDF SAR,
  their PDF feedback sheet where one was issued, and their Word marked copy —
  nothing else.
- **Never put a working file in the delivered package.** Ledgers, resolved
  ledgers, rolls, judgement files and scripts are the run's own scaffolding.
  They stay in the working folder.

## Files

```
SKILL.md
assets/
  rto.mvc.json                  measured template map, RTO identity, marked-copy colours
  rto.aci-culinary.json         measured template map, SIT variant
  rto.aci-construction.json     measured template map, CPC variant
  public-holidays.sa.json       observed SA holidays, 2026–2028
  templates/                    the RTO's supplied .docx templates
examples/
  ledger.example.json           five students: C, part-NYS, non-submission,
                                authorship flag, second attempt; two tools in
                                one file, and an observation sheet filled in
references/
  ledger.md                     the ledger schema — read before writing one
  wisenet-roll.md               who is required to submit, and how the matrix says so
  marked-assessment.md          the green/red copy returned to the student
  annotated-feedback.md         SUPERSEDED picture-based map; margin notes replaced it
  marking-standard.md           how to judge; the authorship rule and its limits
  result-rules.md               S/NYS → C/NYC, resit, invoicing
  date-rules.md                 the four dates and the holiday table
  feedback-writing.md           three places, three lengths, the two-comma rule
  observation-comments.md       the assessor comments area on an observation sheet
  parallel-marking.md           what parallelises, what must not, and the fragment contract
  template-fill.md              OOXML mechanics; the traps that pass every check
  audit-checklist.md            the RTO's checklist mapped to gate checks
  onboarding-rto.md             registering a new RTO's templates
scripts/
  Lib-Docx.ps1                  OOXML: fields, ticks, rows, columns, outcome lines
  Lib-Dates.ps1                 working days, business days, the date block
  Lib-Text.ps1                  sentence splitting and the two comma rules
  Import-WisenetMatrix.ps1      read report 0217, select who must submit
  Get-UnitPrerequisites.ps1     read the unit's Pre-requisite unit from training.gov.au
  Measure-Template.ps1          map a supplied template
  Merge-LedgerFragments.ps1     join per-student fragments into one ledger
  Resolve-MarkingLedger.ps1     validate and derive
  Build-MarkingRecords.ps1      render the three official records, then the marked copies
  Build-MarkedAssessment.ps1    mark the student's own submission
  Build-AnnotatedFeedback.ps1   the annotated map: pages at 75%, notes and arrows
  Test-MarkingRecords.ps1       the blocking gate
  Test-AiFlag.ps1               the authorship rule, with its evidence
  Test-SubmissionBlanks.ps1     unanswered tasks, unsigned lines, undated records
  Test-ObservationComments.ps1  the observation-comment standard, cohort-wide
  Read-Groups.ps1               read every worksheet of 0217, the roster of each group
  Merge-MarkingLedgers.ps1      consolidate runs into one resolved ledger per group
  Set-AmrrColumns.ps1           re-lay a record's column widths, grid and cells together
  Convert-RecordsToPdf.ps1      SARs and feedback sheets to PDF, which is how they leave
  Build-GroupPackage.ps1        group folders, a folder per student, the zip
  Build-InvoiceRequest.ps1      accounts invoice request (PDF): students charged on Resubmission 3
  Test-GroupPackage.ps1         the blocking gate for a consolidated group package
  Test-Install.ps1              prove the skill runs on this machine
```

## Traps worth knowing before you edit the scripts

All of these produce output that passes ordinary checks, so each cost a full
build before it was found.

1. **`xml:space` must be set with an explicit `xml` prefix.** `SetAttribute` on
   the reserved namespace makes `XmlDocument` invent one (`d8p1:space`) — a
   well-formed file **Word refuses to open**. Use `Set-XmlSpacePreserve`.
2. **Every `.ps1` here needs a UTF-8 BOM.** PowerShell 5.1 reads a BOM-less file
   as ANSI. It fails to *parse* with errors pointing nowhere near the cause —
   or, worse, parses fine and silently mojibakes every dash and degree sign it
   writes into a document. `NoMojibake` catches the second mode.
3. **`@($null).Count` is 1, not 0** — so "does this list have anything in it"
   answers yes for a property that does not exist. Count through `Get-Count`.
4. **`"$var:"` is a parse error** (drive-qualified variable). Write `"${var}:"`.
5. **`.//w:p` selects DESCENDANT paragraphs**, so handing `Set-TextInNode` a
   `w:p` — the natural thing to do when ticking one box out of a column of them
   — matched nothing and replaced nothing, silently. Every box on a delivered
   observation sheet stayed empty under a signed record and the gate passed.
   Fixed in `Set-TextInNode`; the lesson is that a no-op is not an error.
6. **`,@($list)` at a function's end, wrapped in `@()` by the caller, is one
   element.** The comma idiom protects a one-item list from unrolling and turns
   every longer one into a single element holding an array. A 28-row observation
   sheet was reported as having one criterion row. Return `@($list)`.
7. **The comma binds tighter than `+` in a PowerShell array literal.**
   `@('a', 'b' + $x, 'c')` is four elements, not three, so a `-join` of it
   silently gains a line break where the concatenation was meant to be.

8. **`Add-CellLine` writes nothing when the cell's last paragraph is empty** —
   it clones that paragraph, finds no run to fill, and returns having appended a
   blank. It reported success while two learners' observation comments went
   missing under a signed record. Fixed by building the run; the lesson is the
   older one, that a no-op is not an error.

9. **A paragraph's own MARK carries a colour, and it is read before the run's.**
   `w:pPr/w:rPr/w:color` tints only the pilcrow, so it changes nothing a reader
   sees — but it is the first `w:color` in the paragraph, and anything asking
   "what colour is this line" finds it first. Three green Satisfactory lines were
   reported as black. `Set-CellText` and `Add-CellLine` now clear it.


Details, plus the nested-array and `SetAttribute`-returns-a-value traps:
[references/template-fill.md](references/template-fill.md).
