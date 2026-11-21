# Gradus Product

**Partly specified.** A student can organise courses into semesters, grade each
course from assignments they enter by hand or fill a course in from its syllabus,
and see a credit-weighted average. Reading a
syllabus is decided and built; importing from the registrar or from Moodle is
still open decision 2 below.

The open decisions and assumptions below do not authorize implementation.

## What is known

A GPA tool for university students. NUmer opens GPA from Study, owns sign-in,
and stores and syncs the grade, course and semester records. The standalone
development app uses its own device-local preferences.

Implemented: semesters, each holding courses; add, edit and delete a course with
a code, title, credit weight and an optional letter chosen by hand; add, edit and
delete assignments inside a course, each with a weight, a maximum score and a
score that stays empty until the work is marked; a credit-weighted average that
excludes letters without quality points; semester and cumulative averages
reported separately; and an all-semesters view grouped by term.

### Filling a course in from its syllabus

A student adding a course can pick its syllabus when NUmer has a syllabus
backend configured and can supply a token the backend verifies. Without a
configured backend, the import control is hidden. The server reads the file
and returns a proposal with the course code, title,
credit value with the unit as printed, and one assignment per row of the
assessment table with its weight. Nothing is applied on its own - the fields are
filled in for the student to check, and the transcript changes only on Save. The
assignments it found are not listed in the form; they are reviewed on the course
once it is saved, where each can be edited or removed like any other.

- The letter grade stays unset and every score stays unmarked. Marks are the
  student's to enter; the import only sets up what to enter them against.
- Each imported assignment is out of 100, because a syllabus states weights and
  never a maximum score.
- Credits are reported in the unit the syllabus printed, usually ECTS, and are
  never converted. What an ECTS credit is worth locally is an institutional rule
  and is not one of ours to invent.
- A field the syllabus did not state is left empty and named on screen. Syllabi
  share no layout, so a partial fill is normal rather than a failure.
- Weights are kept as they were read. A set totalling over 100 is not kept at
  all: the course is saved without it and the card says why. Scaling the
  weights, or trimming an entry to fit, would be a guess.
- The grading table in a syllabus is not imported. Which scale applies is open
  decision 1 below.

**Why a model reads it rather than a parser.** Four real syllabi share no
template: three sit on the NU Course Specification Form, one per term of the
same course, and disagree about the assessment table's columns and numbering
anyway, and the fourth is an instructor's own document that never states credits
at all and carries four other assessment-shaped tables - a weekly schedule, a
table of contents, a percentage-range grading table, and policy prose about late
penalties. A rule parser finds the wrong table before the right one, and fails
worst on exactly the document that needs it most. The same course changes shape again between
instructors and between terms, so there is no stable layout to parse even within
one course code.

So the file is read on the server by a model. Which model is configuration
rather than code - the provider and the model id are both settings, and four
providers are supported. The documented baseline for the default model reads
the five cases in `backend/evals/` exactly: every field and
every assessment row, on repeated runs. That is a real result on a small
sample rather than a guarantee - four documents across two layouts, one of them
read again as a Word conversion of itself - so a
document unlike them still needs evaluation.

The document is untrusted input in a prompt, and is treated as such: quoted
between markers, declared as data rather than instructions, with no tools on the
call and nothing the model returns allowed to select an identifier, a storage
key, a semester or an endpoint. Every value comes back sanitised and
range-checked on both sides. The server extracts the text with `pypdf` for
PDFs or `python-docx` for Word documents and sends only the text to the model.
A syllabus may be a PDF or a Word document, since instructors hand out both.
A scan cannot be imported whichever it arrives as: there is no OCR, and adding
one would be a new decision. Rows are taken as the table states them, so a single
20% row whose notes read "5% each" stays one assignment rather than becoming
four the table never listed.

Extraction has a per-account rate limit, a daily cap for each account and a
daily budget shared by all accounts. The service requires an idempotency key
so a retry can reuse a completed draft while it is cached.

### How a course reaches a grade

The screens and average use the rule in
`gradus_feature/lib/src/domain/course_grade.dart`:

- An assignment scores `earned / maximum x 100`, and contributes
  `percentage x weight / 100` toward the final course grade.
- The current grade averages **only marked work**: the denominator is the weight
  that has actually been marked. An unmarked assignment is never a zero, and a
  course with nothing marked shows `-` rather than `0%`.
- Weights must be above 0, must not exceed 100 each, and must not total more than
  100 for a course. Totals are compared as integer hundredths of a percent, so
  33.34 + 33.33 + 33.33 is accepted as exactly 100.
- A setup totalling less than 100 is incomplete, and the shortfall is named on
  screen rather than absorbed silently.
- `Max possible` is everything already banked plus full marks on every point of
  weight not yet marked, and carries its assumption next to it.
- Marked work normally decides the letter. A manual letter is used when
  nothing is marked, and a manual grade without quality points takes priority.
  The screen indicates which source is in use.
- Pass/fail and courses switched out of the GPA are described below.

Averages display to two decimals and percentages to one. Nothing rounds before
it is displayed.

## What is assumed, pending confirmation

- A student enters or imports courses, each with a title, a credit weight and a
  grade, and sees a credit-weighted average.
- An operator role exists in the authentication seam, distinct from a student.
  What an operator can actually do here is undecided.

## Open decisions

Each of these changes what gets built. None should be guessed.

1. **Whether a course may state its own percentage cutoffs.** The scale is
   settled, but the cutoffs under it are faculty discretion, so a syllabus is
   entitled to print a different table. Today one table applies to every course
   and a student whose course differs has to correct the letter by hand.
2. **Where course data comes from.** Student-entered, read from a syllabus,
   imported from the registrar, pulled from Moodle, or some combination. This
   decides whether a backend is needed at all, and whether grades are ever
   writable by the student.

   Registrar sync is feasible and already solved elsewhere: NU's own Nuspace
   project fetches the public course catalog with no credentials, and, with a
   student's login, reads current enrolment as JSON and parses the unofficial
   transcript PDF - which carries the whole academic history with official
   grade points already in it. Moodle is untouched ground by comparison; its
   web services may not even be enabled, and letter thresholds there are set per
   course. Whether any of this belongs here at all depends on whether Gradus
   replaces the existing Nuspace Courses tab, embeds in it, or stands apart.

   Four rules hold whenever it is built, and are not open:

   - Do not scrape a registrar or an LMS where an API or a JSON endpoint exists.
   - Never store a registrar password, and never hold an LMS token server-side
     if it can live on the device. A student handing over a university password
     is a cost no amount of care at the server removes, so the UI says so
     plainly.
   - Never disable TLS verification, whatever a reference implementation does.
   - Extraction proposes, the student confirms, and the confirmation is what
     persists.

   Automated access to university systems with a student's own credentials is
   also an acceptable-use question for NU IT before it is a technical one.
3. **Whether Gradus needs its own persistent backend.** NUmer stores and syncs
   its transcript records. The Gradus backend currently handles syllabus
   extraction and has no persistent storage.
4. **What an operator does.** Read aggregate statistics, correct a scale,
   nothing at all.
5. **Which GPA definitions are needed.** Term and cumulative are implemented and
   shown apart. Major-only is not, because nothing records what a major is.
6. **Whether projections are in scope** - "what do I need this term to reach X".
   Not implemented, and deliberately: a projection that assumes the current
   average continues over the remaining weight is arithmetically identical to the
   current average, so shipping it as a second figure would restate one number as
   though it were a forecast. `Max possible` is a bound, not a prediction, and
   says so on screen. A target-driven projection - "what must I score to reach
   3.5" - is a different calculation and still undecided.

## The grade scale

Settled, and taken from NU rather than invented. The quality points are the
Common Grading Scale the registrar publishes for all undergraduate programs:
`A` 4.00, `A-` 3.67, `B+` 3.33, `B` 3.00, `B-` 2.67, `C+` 2.33, `C` 2.00,
`C-` 1.67, `D+` 1.33, `D` 1.00, `F` 0.00. There is no `A+`, `D-`, `F+` or `F-`,
and the scale refuses those letters rather than inventing a value for them.

The percentage cutoffs are the ones the Course Specification Form prints, and
every syllabus in `backend/evals/` agrees on them across three terms and two
schools: 95, 90, 85, 80, 75, 70, 65, 60, 55, 50, and everything below is `F`.
They open on multiples of five, which a test pins.

Two things about that are worth stating rather than assuming. The cutoffs are
faculty discretion, not a university-wide rule - NU's own wording is "as
determined by the faculty" - so a course whose syllabus prints a different table
is entitled to, and the student would have to correct the letter by hand. And a
`P` earns no quality points but is not a zero: it leaves the average untouched
rather than dragging it down, because a course that does not weigh on the GPA is
absent from the divisor as well as the total.

### Grades that are not marks

NU also issues `P`, `AU`, `I`, `IP`, `W` and `AW`, and all six are here. None
carries quality points, so none moves the average. They divide on the second
question, which is whether the credit was attempted at all:

| Grade | In the average | In attempted credit |
|---|---|---|
| `P` | No | **Yes** - a pass is credit earned |
| `AU` `I` `IP` `W` `AW` | No | No - audited, unfinished or withdrawn |

That distinction is why `Grade` carries two flags rather than one. A pass sits
in the credits a student attempted and leaves the average untouched; a
withdrawal sits in neither, so a dropped course does not quietly inflate the
credits a transcript claims.

**A grade of this kind stands over marked work.** The percentage bands only ever
yield a letter that earns points, so a letter earning none was chosen
deliberately and states something no score can: a student who sat a midterm and
then withdrew has a `W`, not the `C+` the midterm came to. The percentage is
still shown; it just no longer decides the letter.

`GradeScale` stays an interface. A scale that declines to map percentages
returns no letter, and the feature then shows the percentage alone rather than
claiming a grade it cannot justify.

## What is deliberately not here

Anything about implementation. Layers, boundaries and the control inventory are
in [ARCHITECTURE.md](./ARCHITECTURE.md).
