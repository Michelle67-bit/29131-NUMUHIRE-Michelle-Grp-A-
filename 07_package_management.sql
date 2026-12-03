-- ============================================================
-- Phase 5 : Package management (DBA script)
-- Project : AUCA Registrar Module 2.0 (INSY 8311, Assignment 5)
-- Author  : NUMUHIRE Michelle | ID: 29131
-- ============================================================
SET SERVEROUTPUT ON
SET LINESIZE 200
SET PAGESIZE 100
COLUMN object_name FORMAT A28
COLUMN name        FORMAT A28
COLUMN referenced_name FORMAT A24

-- 1. The four packages: specification and body, status, source lines
SELECT o.object_name,
       o.object_type,
       o.status,
       (SELECT COUNT(*)
        FROM   user_source s
        WHERE  s.name = o.object_name
        AND    s.type = o.object_type) AS source_lines
FROM   user_objects o
WHERE  o.object_type IN ('PACKAGE', 'PACKAGE BODY')
AND    o.object_name IN ('REG_CONSTANTS_PKG', 'REG_UTIL_PKG', 'REGISTRAR_PKG', 'REPORT_PKG')
ORDER  BY o.object_name, o.object_type;

-- 2. Who depends on reg_constants_pkg and reg_util_pkg?
SELECT referenced_name, name AS dependent_object, type AS dependent_type
FROM   user_dependencies
WHERE  referenced_name IN ('REG_CONSTANTS_PKG', 'REG_UTIL_PKG')
AND    referenced_type = 'PACKAGE'
AND    name NOT IN ('REG_CONSTANTS_PKG', 'REG_UTIL_PKG')
ORDER  BY referenced_name, name, type;

-- 3. Recompile only the body of registrar_pkg and check it is still VALID
ALTER PACKAGE registrar_pkg COMPILE BODY;

SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_name = 'REGISTRAR_PKG'
ORDER  BY object_type;

-- 4. Retire the old Assignment 4 standalone objects
-- 4a. Does any package still use them? (must return no rows)
SELECT name AS dependent_object, type AS dependent_type, referenced_name
FROM   user_dependencies
WHERE  referenced_name IN ('FN_LETTER_GRADE', 'FN_STUDENT_NAME', 'FN_SEATS_LEFT',
                           'FN_STUDENT_AVERAGE', 'FN_CAN_ENROLL', 'PR_LOG_ACTION',
                           'PR_ROUND_SCORE', 'PR_ENROLL_STUDENT', 'PR_RECORD_SCORE',
                           'PR_RECALCULATE_GPA', 'PR_RECALCULATE_ALL_GPAS',
                           'PR_COURSE_REPORT')
AND    referenced_type IN ('FUNCTION', 'PROCEDURE')
AND    type IN ('PACKAGE', 'PACKAGE BODY');

-- 4b. Drop them (only those that exist; the old objects that depend on each
--     other are dropped together, so no order problem)
BEGIN
  FOR r IN (SELECT object_name, object_type
            FROM   user_objects
            WHERE  object_type IN ('FUNCTION', 'PROCEDURE')
            AND    object_name IN ('FN_LETTER_GRADE', 'FN_STUDENT_NAME', 'FN_SEATS_LEFT',
                                   'FN_STUDENT_AVERAGE', 'FN_CAN_ENROLL', 'PR_LOG_ACTION',
                                   'PR_ROUND_SCORE', 'PR_ENROLL_STUDENT', 'PR_RECORD_SCORE',
                                   'PR_RECALCULATE_GPA', 'PR_RECALCULATE_ALL_GPAS',
                                   'PR_COURSE_REPORT'))
  LOOP
    EXECUTE IMMEDIATE 'DROP ' || r.object_type || ' ' || r.object_name;
    DBMS_OUTPUT.PUT_LINE('Dropped ' || r.object_type || ' ' || r.object_name);
  END LOOP;
END;
/

-- 4c. What is left in the schema
SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_type IN ('FUNCTION', 'PROCEDURE', 'PACKAGE', 'PACKAGE BODY')
ORDER  BY object_type, object_name;
