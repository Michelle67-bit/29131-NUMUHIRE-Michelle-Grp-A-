-- ============================================================
-- Phase 3 : Audit, cascade and statement-level triggers
-- Project : Guarding the Registrar Data - Triggers (INSY 8311, Assignment 6)
-- ============================================================
SET SERVEROUTPUT ON

-- ===========================================
-- TRIGGER : trg_enrollments_audit
-- Table   : ENROLLMENTS
-- Timing  : AFTER | Level: ROW
-- Events  : INSERT OR UPDATE OR DELETE
-- Rules   : R7
-- Author  : NUMUHIRE Michelle | ID: 29131
-- ===========================================
CREATE OR REPLACE TRIGGER trg_enrollments_audit
AFTER INSERT OR UPDATE OR DELETE ON enrollments
FOR EACH ROW
DECLARE
  v_action CHAR(1);
BEGIN
  IF INSERTING THEN
    v_action := 'I';
  ELSIF UPDATING THEN
    v_action := 'U';
  ELSE
    v_action := 'D';
  END IF;

  -- :OLD is NULL for an INSERT and :NEW is NULL for a DELETE
  INSERT INTO enrollment_audit
         (audit_id, enrollment_id, student_id, course_id, action,
          old_status, new_status, old_score, new_score, old_grade, new_grade)
  VALUES (enrollment_audit_seq.NEXTVAL,
          NVL(:NEW.enrollment_id, :OLD.enrollment_id),
          NVL(:NEW.student_id,    :OLD.student_id),
          NVL(:NEW.course_id,     :OLD.course_id),
          v_action,
          :OLD.status, :NEW.status,
          :OLD.score,  :NEW.score,
          :OLD.grade,  :NEW.grade);
END trg_enrollments_audit;
/
SHOW ERRORS

-- ===========================================
-- TRIGGER : trg_students_status_cascade
-- Table   : STUDENTS
-- Timing  : AFTER | Level: ROW (with WHEN)
-- Events  : UPDATE OF status
-- Rules   : R8
-- Author  : NUMUHIRE Michelle | ID: 29131
-- ===========================================
-- The WHEN clause cannot use package constants, so the literal 'Active'
-- is written here; the body only runs for Active -> anything else.
CREATE OR REPLACE TRIGGER trg_students_status_cascade
AFTER UPDATE OF status ON students
FOR EACH ROW
WHEN (OLD.status = 'Active' AND NEW.status <> 'Active')
BEGIN
  UPDATE enrollments
  SET    status = 'Dropped'
  WHERE  student_id = :NEW.student_id
  AND    status     = reg_constants_pkg.c_enroll_status_active;

  DBMS_OUTPUT.PUT_LINE('Student ' || :NEW.student_id || ' is now ' || :NEW.status ||
                       ': ' || SQL%ROWCOUNT || ' enrollment(s) set to Dropped');
END trg_students_status_cascade;
/
SHOW ERRORS

-- ===========================================
-- TRIGGER : trg_enrollments_capacity
-- Table   : ENROLLMENTS
-- Timing  : AFTER | Level: STATEMENT
-- Events  : INSERT OR UPDATE OF status
-- Rules   : R4
-- Author  : NUMUHIRE Michelle | ID: 29131
-- ===========================================
-- Statement level: the check reads ENROLLMENTS, which a row-level trigger
-- must not do (ORA-04091). It runs once, after all rows are in place.
CREATE OR REPLACE TRIGGER trg_enrollments_capacity
AFTER INSERT OR UPDATE OF status ON enrollments
BEGIN
  FOR r IN (SELECT c.course_code, c.max_students, COUNT(*) AS active_count
            FROM   enrollments e
                   JOIN courses c ON c.course_id = e.course_id
            WHERE  e.status = reg_constants_pkg.c_enroll_status_active
            GROUP  BY c.course_id, c.course_code, c.max_students
            HAVING COUNT(*) > c.max_students
            ORDER  BY c.course_code)
  LOOP
    trg_support_pkg.raise_error(trg_support_pkg.c_err_course_full,
                                r.course_code || ' has ' || r.active_count ||
                                ' of ' || r.max_students || ' seats taken');
  END LOOP;
END trg_enrollments_capacity;
/
SHOW ERRORS

-- ===========================================
-- TRIGGER : trg_enrollments_maintenance
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: STATEMENT
-- Events  : INSERT OR UPDATE OR DELETE
-- Rules   : R10
-- Author  : NUMUHIRE Michelle | ID: 29131
-- ===========================================
-- Statement level, because the rule does not depend on any row: the flag
-- is checked once, before any row is touched, so a blocked statement
-- does no work (and a statement that matches 0 rows is blocked too).
CREATE OR REPLACE TRIGGER trg_enrollments_maintenance
BEFORE INSERT OR UPDATE OR DELETE ON enrollments
BEGIN
  IF trg_support_pkg.is_maintenance_mode THEN
    trg_support_pkg.raise_error(trg_support_pkg.c_err_maintenance_mode,
                                'ENROLLMENTS cannot be changed right now');
  END IF;
END trg_enrollments_maintenance;
/
SHOW ERRORS

-- ------------------------------------------------------------
-- README QUESTION 1 EXPERIMENT (optional, keep it commented out)
-- Run it yourself, take the screenshot of the error, then DROP the
-- experimental trigger. It is a separate trigger so the real ones stay clean.
--
-- CREATE OR REPLACE TRIGGER trg_experiment_capacity
-- BEFORE INSERT ON enrollments
-- FOR EACH ROW
-- DECLARE
--   v_active NUMBER;
--   v_max    courses.max_students%TYPE;
-- BEGIN
--   SELECT COUNT(*) INTO v_active FROM enrollments
--   WHERE  course_id = :NEW.course_id AND status = 'Active';
--   SELECT max_students INTO v_max FROM courses WHERE course_id = :NEW.course_id;
--   IF v_active >= v_max THEN
--     trg_support_pkg.raise_error(trg_support_pkg.c_err_course_full);
--   END IF;
-- END;
-- /
-- INSERT INTO enrollments (enrollment_id, student_id, course_id)
-- SELECT enrollment_seq.NEXTVAL, student_id, 103 FROM students WHERE student_id IN (1011, 1012);
-- ROLLBACK;
-- DROP TRIGGER trg_experiment_capacity;
-- ------------------------------------------------------------
