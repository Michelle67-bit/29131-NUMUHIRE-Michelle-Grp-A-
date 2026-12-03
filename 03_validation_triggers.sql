-- ============================================================
-- Phase 2 : Row-level validation triggers (BEFORE)
-- Project : Guarding the Registrar Data - Triggers (INSY 8311, Assignment 6)
-- No trigger contains COMMIT / ROLLBACK, and every error goes through
-- trg_support_pkg.raise_error with a constant of that package.
-- ============================================================
SET SERVEROUTPUT ON

-- ===========================================
-- TRIGGER : trg_students_validate
-- Table   : STUDENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT OR UPDATE
-- Rules   : R1
-- Author  : NUMUHIRE Michelle | ID: 29131
-- ===========================================
CREATE OR REPLACE TRIGGER trg_students_validate
BEFORE INSERT OR UPDATE ON students
FOR EACH ROW
BEGIN
  -- clean the values
  :NEW.first_name := INITCAP(TRIM(:NEW.first_name));
  :NEW.last_name  := INITCAP(TRIM(:NEW.last_name));
  :NEW.email      := LOWER(TRIM(:NEW.email));

  -- default status
  IF :NEW.status IS NULL THEN
    :NEW.status := reg_constants_pkg.c_status_active;
  END IF;

  -- e-mail needs an '@' and a '.' after it
  IF :NEW.email IS NOT NULL
     AND (INSTR(:NEW.email, '@') = 0
          OR INSTR(:NEW.email, '.', INSTR(:NEW.email, '@')) = 0) THEN
    trg_support_pkg.raise_error(trg_support_pkg.c_err_invalid_student,
                                'invalid e-mail "' || :NEW.email || '"');
  END IF;

  -- status must be one of the four allowed values
  IF :NEW.status NOT IN ('Active', 'Inactive', 'Suspended', 'Graduated') THEN
    trg_support_pkg.raise_error(trg_support_pkg.c_err_invalid_student,
                                'invalid status "' || :NEW.status || '"');
  END IF;
END trg_students_validate;
/
SHOW ERRORS

-- ===========================================
-- TRIGGER : trg_enrollments_before_insert
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT
-- Rules   : R2, R3, R11
-- Author  : NUMUHIRE Michelle | ID: 29131
-- ===========================================
CREATE OR REPLACE TRIGGER trg_enrollments_before_insert
BEFORE INSERT ON enrollments
FOR EACH ROW
DECLARE
  v_status students.status%TYPE;
  v_gpa    students.gpa%TYPE;
  v_code   courses.course_code%TYPE;
BEGIN
  -- R2: defaults
  :NEW.enrollment_date := NVL(:NEW.enrollment_date, SYSDATE);
  :NEW.status          := NVL(:NEW.status, reg_constants_pkg.c_enroll_status_active);

  -- Look up the student and the course. An unknown student or course is
  -- left to the foreign keys, so NO_DATA_FOUND just ends the trigger.
  BEGIN
    SELECT status, gpa INTO v_status, v_gpa
    FROM   students WHERE student_id = :NEW.student_id;

    SELECT course_code INTO v_code
    FROM   courses WHERE course_id = :NEW.course_id;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RETURN;
  END;

  -- R3: only Active students
  IF v_status <> reg_constants_pkg.c_status_active THEN
    trg_support_pkg.raise_error(trg_support_pkg.c_err_student_not_active,
                                'student ' || :NEW.student_id || ' is ' || v_status);
  END IF;

  -- R11: 500-level courses need a GPA of at least 3.0
  IF SUBSTR(REGEXP_SUBSTR(v_code, '[0-9]+'), 1, 1) = '5'
     AND NVL(v_gpa, 0) < reg_constants_pkg.c_min_gpa_level_500 THEN
    trg_support_pkg.raise_error(trg_support_pkg.c_err_gpa_too_low,
                                'student ' || :NEW.student_id || ' has GPA ' ||
                                NVL(TO_CHAR(v_gpa), 'none') || ' for ' || v_code);
  END IF;
END trg_enrollments_before_insert;
/
SHOW ERRORS

-- ===========================================
-- TRIGGER : trg_enrollments_score
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT OR UPDATE OF score, grade
-- Rules   : R5, R6
-- Author  : NUMUHIRE Michelle | ID: 29131
-- ===========================================
-- FOLLOWS makes the firing order explicit: on an INSERT the defaults and
-- student checks run first, then the score is validated.
CREATE OR REPLACE TRIGGER trg_enrollments_score
BEFORE INSERT OR UPDATE OF score, grade ON enrollments
FOR EACH ROW
FOLLOWS trg_enrollments_before_insert
BEGIN
  -- R6: the grade cannot be changed on its own
  IF UPDATING('GRADE') AND NOT UPDATING('SCORE')
     AND (:NEW.grade <> :OLD.grade
          OR (:NEW.grade IS NULL     AND :OLD.grade IS NOT NULL)
          OR (:NEW.grade IS NOT NULL AND :OLD.grade IS NULL)) THEN
    trg_support_pkg.raise_error(trg_support_pkg.c_err_grade_change,
                                'enrollment ' || :OLD.enrollment_id ||
                                ': change the score instead');
  END IF;

  -- R5: range, rounding and derived grade
  IF :NEW.score IS NOT NULL
     AND (:NEW.score < reg_constants_pkg.c_score_min
          OR :NEW.score > reg_constants_pkg.c_score_max) THEN
    trg_support_pkg.raise_error(trg_support_pkg.c_err_invalid_score,
                                'score ' || :NEW.score || ' is outside ' ||
                                reg_constants_pkg.c_score_min || '-' ||
                                reg_constants_pkg.c_score_max);
  END IF;

  :NEW.score := reg_util_pkg.round_score(:NEW.score);
  :NEW.grade := reg_util_pkg.letter_grade(:NEW.score);
END trg_enrollments_score;
/
SHOW ERRORS

-- ===========================================
-- TRIGGER : trg_courses_protect
-- Table   : COURSES
-- Timing  : BEFORE | Level: ROW
-- Events  : DELETE OR UPDATE OF max_students
-- Rules   : R9
-- Author  : NUMUHIRE Michelle | ID: 29131
-- ===========================================
CREATE OR REPLACE TRIGGER trg_courses_protect
BEFORE DELETE OR UPDATE OF max_students ON courses
FOR EACH ROW
DECLARE
  v_count NUMBER;
BEGIN
  IF DELETING THEN
    SELECT COUNT(*) INTO v_count
    FROM   enrollments
    WHERE  course_id = :OLD.course_id;

    IF v_count > 0 THEN
      trg_support_pkg.raise_error(trg_support_pkg.c_err_course_in_use,
                                  :OLD.course_code || ' still has ' || v_count || ' enrollment(s)');
    END IF;

  ELSIF UPDATING THEN
    SELECT COUNT(*) INTO v_count
    FROM   enrollments
    WHERE  course_id = :OLD.course_id
    AND    status    = reg_constants_pkg.c_enroll_status_active;

    IF :NEW.max_students < v_count THEN
      trg_support_pkg.raise_error(trg_support_pkg.c_err_capacity_too_low,
                                  :OLD.course_code || ' has ' || v_count ||
                                  ' Active enrollments, new capacity is ' || :NEW.max_students);
    END IF;
  END IF;
END trg_courses_protect;
/
SHOW ERRORS
