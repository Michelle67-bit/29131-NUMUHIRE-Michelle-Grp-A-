-- ============================================================
-- Phase 0 : Setup and SQL baseline
-- Project : Guarding the Registrar Data - Triggers (INSY 8311, Assignment 6)
-- Run as  : lecturer user, XEPDB1
-- Author  : NUMUHIRE Michelle | ID: 29131
-- ============================================================
SET SERVEROUTPUT ON
SET LINESIZE 200
SET PAGESIZE 100

-- ------------------------------------------------------------
-- 0.1 Audit table and sequence (created only when missing).
--     The "old_*/new_*" columns are copied from ENROLLMENTS with
--     CREATE TABLE ... AS SELECT, so they get exactly the same
--     data types as the original columns.
-- ------------------------------------------------------------
DECLARE
  v_n NUMBER;
BEGIN
  SELECT COUNT(*) INTO v_n FROM user_tables WHERE table_name = 'ENROLLMENT_AUDIT';
  IF v_n = 0 THEN
    EXECUTE IMMEDIATE '
      CREATE TABLE enrollment_audit AS
      SELECT enrollment_id,
             student_id,
             course_id,
             status AS old_status,
             status AS new_status,
             score  AS old_score,
             score  AS new_score,
             grade  AS old_grade,
             grade  AS new_grade
      FROM   enrollments
      WHERE  1 = 0';
    EXECUTE IMMEDIATE 'ALTER TABLE enrollment_audit ADD (audit_id NUMBER, action CHAR(1))';
    EXECUTE IMMEDIATE 'ALTER TABLE enrollment_audit ADD (changed_by VARCHAR2(30) DEFAULT USER)';
    EXECUTE IMMEDIATE 'ALTER TABLE enrollment_audit ADD (changed_at TIMESTAMP DEFAULT SYSTIMESTAMP)';
    EXECUTE IMMEDIATE 'ALTER TABLE enrollment_audit ADD CONSTRAINT pk_enrollment_audit PRIMARY KEY (audit_id)';
    EXECUTE IMMEDIATE 'ALTER TABLE enrollment_audit ADD CONSTRAINT ck_enrollment_audit_action CHECK (action IN (''I'', ''U'', ''D''))';
    DBMS_OUTPUT.PUT_LINE('ENROLLMENT_AUDIT created');
  ELSE
    DBMS_OUTPUT.PUT_LINE('ENROLLMENT_AUDIT already exists: kept');
  END IF;

  SELECT COUNT(*) INTO v_n FROM user_sequences WHERE sequence_name = 'ENROLLMENT_AUDIT_SEQ';
  IF v_n = 0 THEN
    EXECUTE IMMEDIATE 'CREATE SEQUENCE enrollment_audit_seq START WITH 1 INCREMENT BY 1 NOCACHE';
    DBMS_OUTPUT.PUT_LINE('ENROLLMENT_AUDIT_SEQ created');
  ELSE
    DBMS_OUTPUT.PUT_LINE('ENROLLMENT_AUDIT_SEQ already exists: kept');
  END IF;
END;
/

-- Check: columns and types
SELECT column_name, data_type, data_length, nullable, data_default
FROM   user_tab_columns
WHERE  table_name = 'ENROLLMENT_AUDIT'
ORDER  BY column_id;

-- ------------------------------------------------------------
-- 0.2 SQL baseline (run again at the end of the project)
-- ------------------------------------------------------------

-- Baseline 1: grade mismatches (correct grade calculated with CASE, rule R5)
SELECT e.enrollment_id,
       s.first_name || ' ' || s.last_name AS student_name,
       c.course_code,
       e.score,
       e.grade                            AS stored_grade,
       CASE WHEN e.score >= 90 THEN 'A'
            WHEN e.score >= 80 THEN 'B'
            WHEN e.score >= 70 THEN 'C'
            WHEN e.score >= 60 THEN 'D'
            ELSE 'F'
       END                                AS correct_grade
FROM   enrollments e
       JOIN students s ON s.student_id = e.student_id
       JOIN courses  c ON c.course_id  = e.course_id
WHERE  e.score IS NOT NULL
AND    (e.grade IS NULL
        OR e.grade <> CASE WHEN e.score >= 90 THEN 'A'
                           WHEN e.score >= 80 THEN 'B'
                           WHEN e.score >= 70 THEN 'C'
                           WHEN e.score >= 60 THEN 'D'
                           ELSE 'F' END)
ORDER  BY e.enrollment_id;

-- Baseline 2: capacity check (an empty result is a valid answer)
SELECT c.course_code,
       c.max_students,
       COUNT(e.enrollment_id) AS active_enrollments
FROM   courses c
       JOIN enrollments e ON e.course_id = c.course_id AND e.status = 'Active'
GROUP  BY c.course_id, c.course_code, c.max_students
HAVING COUNT(e.enrollment_id) > c.max_students
ORDER  BY c.course_code;

-- Baseline 3: formatting check (e-mail not lower case, names not proper case)
SELECT student_id, first_name, last_name, email
FROM   students
WHERE  email      <> LOWER(email)
OR     first_name <> INITCAP(first_name)
OR     last_name  <> INITCAP(last_name)
ORDER  BY student_id;
