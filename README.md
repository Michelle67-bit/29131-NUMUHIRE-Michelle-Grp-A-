# Guarding the Registrar Data (Triggers): INSY 8311, Assignment 6

**Author:** NUMUHIRE Michelle | **ID:** 29131
**Branch:** `29131_michelle_numuhire_assignment6`

> This README is a **skeleton**. The assignment requires it to be written by you, from your own
> testing. Replace every `TODO` with your own words and delete this note.

## 1. How the project is organised
TODO: one line per script (01 to 07) and the order to run them (Assignment 5 packages must exist first).

## 2. Phase 0 baseline: rows returned
| Query | Rows returned |
|---|---|
| Grade mismatches | TODO |
| Capacity check (an empty result is a valid answer) | TODO |
| Formatting check | TODO |

After the project (script 07): TODO.

## 3. How the triggers work together
TODO: which trigger protects which rule, and how the cascade (R8) touches the ENROLLMENTS triggers.

## 4. Order in which the triggers fire for an INSERT on ENROLLMENTS
TODO: list the order you observed (statement-level and row-level, BEFORE and AFTER). Say how you
checked it and what `FOLLOWS` does.

## 5. Design decisions
TODO

## 6. README questions
**Q1 (Phase 3).** Put the R4 check inside `trg_enrollments_before_insert` and test it with an
`INSERT ... SELECT`. Screenshot of the error: TODO. What it means and why the statement-level trigger
solves it: TODO

**Q2 (Phase 5).** `ALTER TRIGGER` is DDL: what does that mean for uncommitted changes, and why is
trigger management kept out of the Go-Live test? TODO

**Q3 (Phase 5).** Which checks in your Assignment 5 `registrar_pkg` became redundant now that the
triggers enforce R3, R4 and R11? Would you remove or keep them, and why? TODO

## 7. Lessons learned
TODO

## 8. Challenges faced
TODO (real problems you hit while compiling and testing)
