# Exam zips

One zip for each exam, for example `maths-2025.zip`. `php artisan dugsi:seed-exams` loads them all into the app
(see "Load the exams" in [docs/deploy-cpanel.md](../docs/deploy-cpanel.md)). Running it again corrects what changed.

To load many at once in the admin, put the exam zips together in one big zip and upload that with **Load exam file**.

**Keep this repository private.** These are the real questions, answers and solutions that students pay for,
and git keeps every file it was ever given, also after it is deleted. So this repository must never be made public again.

Inside a zip:

| File | |
|---|---|
| `quiz.json` | the questions |
| `images/` | the pictures of the questions, if there are any |
| `exam.pdf` | the exam paper (optional) |
| `solutions.pdf` | the solutions (optional) |

`quiz.json` (text between `$` signs is a LaTeX formula; `correct` counts from 0):

```json
{
  "grade": "Grade 12",
  "subject": "Mathematics",
  "year": 2025,
  "time_limit_minutes": 120,
  "questions": [
    {
      "number": 1,
      "topic": "Algebra",
      "prompt": "Solve $2x + 3 = 11$.",
      "image": "images/q1.png",
      "options": ["$3$", "$4$", "$5$", "$7$"],
      "correct": 1,
      "steps": ["Take 3 from both sides: $2x = 8$.", "Divide by 2: $x = 4$."]
    }
  ]
}
```
