-- ============================================================
-- Phase 5 : Trigger management (DBA script)
-- Project : Guarding the Registrar Data - Triggers (INSY 8311, Assignment 6)
-- Run it AFTER the Go-Live test. ALTER TRIGGER is DDL: it commits the
-- current transaction, so it is kept out of the test script.
-- Author  : NUMUHIRE Michelle | ID: 29131
-- ============================================================
SET SERVEROUTPUT ON
SET LINESIZE 200
SET PAGESIZE 100
COLUMN trigger_name FORMAT A32
COLUMN table_name   FORMAT A14
COLUMN trigger_type FORMAT A24
COLUMN triggering_event FORMAT A34

-- 1. All triggers of the project
SELECT trigger_name, table_name, trigger_type, triggering_event, status
FROM   user_triggers
WHERE  trigger_name LIKE 'TRG\_%' ESCAPE '\'
ORDER  BY table_name, trigger_name;

-- 2. Disable the audit trigger and show that no audit row is written
ALTER TRIGGER trg_enrollments_audit DISABLE;

SELECT COUNT(*) AS audit_rows_of_enrollment_1_before
FROM   enrollment_audit WHERE enrollment_id = 1;

UPDATE enrollments SET score = score WHERE enrollment_id = 1;

SELECT COUNT(*) AS audit_rows_of_enrollment_1_after
FROM   enrollment_audit WHERE enrollment_id = 1;

ROLLBACK;

ALTER TRIGGER trg_enrollments_audit ENABLE;

-- 3. Every trigger and the package are VALID and ENABLED
SELECT o.object_name, o.object_type, o.status AS object_status, t.status AS trigger_status
FROM   user_objects o
       LEFT JOIN user_triggers t ON t.trigger_name = o.object_name
WHERE  (o.object_type = 'TRIGGER' AND o.object_name LIKE 'TRG\_%' ESCAPE '\')
OR     o.object_name = 'TRG_SUPPORT_PKG'
ORDER  BY o.object_type, o.object_name;

-- 4. The three Phase 0 baseline queries again
-- Baseline 1: grade mismatches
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

-- Baseline 2: capacity check
SELECT c.course_code,
       c.max_students,
       COUNT(e.enrollment_id) AS active_enrollments
FROM   courses c
       JOIN enrollments e ON e.course_id = c.course_id AND e.status = 'Active'
GROUP  BY c.course_id, c.course_code, c.max_students
HAVING COUNT(e.enrollment_id) > c.max_students
ORDER  BY c.course_code;

-- Baseline 3: formatting check
SELECT student_id, first_name, last_name, email
FROM   students
WHERE  email      <> LOWER(email)
OR     first_name <> INITCAP(first_name)
OR     last_name  <> INITCAP(last_name)
ORDER  BY student_id;
