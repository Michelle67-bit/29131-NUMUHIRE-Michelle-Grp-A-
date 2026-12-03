# Registrar Module 2.0: INSY 8311, Assignment 5

**Author:** NUMUHIRE Michelle | **ID:** 29131
**Branch:** `29131_michelle_numuhire_assignment5`

> This README is a **skeleton**. The assignment requires it to be written by you,
> from your own testing. Replace every `TODO` with your own words and delete this note.

## 1. How the project is organised
TODO: one line per script (01 to 07) saying what it creates and the order to run them.

## 2. Package dependencies
TODO: which package uses which (draw a small diagram or list), based on what you see in
`USER_DEPENDENCIES` (script 07).

## 3. Public and private elements
| Package | Public elements | Private elements | Why private? |
|---|---|---|---|
| reg_constants_pkg | TODO | none | TODO |
| reg_util_pkg | TODO | TODO | TODO |
| registrar_pkg | TODO | TODO (every private element must be justified) | TODO |
| report_pkg | TODO | TODO | TODO |

## 4. README questions
**Q1 (Phase 1).** Why does reg_constants_pkg have no body? What must be recompiled if the
tuition rate changes next year? TODO (use what you saw in USER_DEPENDENCIES).

**Q2 (Phase 3).** When does the initialization section run? What did you observe when you called the
package a second time in the same session, and then in a new session? TODO (describe your own runs).

**Q3 (Phase 5).** After the ROLLBACK, `print_session_summary` printed TODO. Why did the counters
(not) go back to their earlier values? TODO

**Q4 (Phase 5).** Why does changing a package body not force the calling objects to be recompiled,
while changing a specification can? TODO

## 5. Overloading (Phase 2)
TODO: in your own words, how Oracle chooses between the versions of `student_name` / `seats_left`.

## 6. Lessons learned
TODO

## 7. Challenges faced
TODO (real problems you hit while compiling and testing, and how you solved them)
