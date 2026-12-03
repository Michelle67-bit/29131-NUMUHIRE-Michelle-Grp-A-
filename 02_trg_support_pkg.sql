-- ===========================================
-- PACKAGE : trg_support_pkg
-- Purpose : error codes, standard error messages and maintenance mode
--           shared by all triggers
-- Public  : c_err_invalid_student, c_err_student_not_active,
--           c_err_course_full, c_err_invalid_score, c_err_grade_change,
--           c_err_course_in_use, c_err_capacity_too_low,
--           c_err_maintenance_mode, c_err_gpa_too_low,
--           raise_error, set_maintenance_mode, is_maintenance_mode
-- Private : error_text (function), g_maintenance (variable)
-- Author  : NUMUHIRE Michelle | ID: 29131
-- ===========================================
CREATE OR REPLACE PACKAGE trg_support_pkg
IS
  c_err_invalid_student    CONSTANT PLS_INTEGER := -20101;
  c_err_student_not_active CONSTANT PLS_INTEGER := -20102;
  c_err_course_full        CONSTANT PLS_INTEGER := -20103;
  c_err_invalid_score      CONSTANT PLS_INTEGER := -20104;
  c_err_grade_change       CONSTANT PLS_INTEGER := -20105;
  c_err_course_in_use      CONSTANT PLS_INTEGER := -20106;
  c_err_capacity_too_low   CONSTANT PLS_INTEGER := -20107;
  c_err_maintenance_mode   CONSTANT PLS_INTEGER := -20108;
  c_err_gpa_too_low        CONSTANT PLS_INTEGER := -20109;

  PROCEDURE raise_error (p_code   IN PLS_INTEGER,
                         p_detail IN VARCHAR2 DEFAULT NULL);

  PROCEDURE set_maintenance_mode (p_on IN BOOLEAN);

  FUNCTION is_maintenance_mode RETURN BOOLEAN;
END trg_support_pkg;
/

CREATE OR REPLACE PACKAGE BODY trg_support_pkg
IS
  -- Private flag: can only be changed through set_maintenance_mode
  g_maintenance BOOLEAN := FALSE;

  -- ----------------------------------------------------------
  -- PRIVATE error_text | IN p_code | standard text of an error code
  -- ----------------------------------------------------------
  FUNCTION error_text (p_code IN PLS_INTEGER) RETURN VARCHAR2
  IS
  BEGIN
    RETURN CASE p_code
             WHEN c_err_invalid_student    THEN 'Invalid student data'
             WHEN c_err_student_not_active THEN 'Student is not active'
             WHEN c_err_course_full        THEN 'Course is full'
             WHEN c_err_invalid_score      THEN 'Invalid score'
             WHEN c_err_grade_change       THEN 'A grade cannot be changed on its own'
             WHEN c_err_course_in_use      THEN 'Course is in use'
             WHEN c_err_capacity_too_low   THEN 'Capacity is lower than the current enrollments'
             WHEN c_err_maintenance_mode   THEN 'Maintenance mode is on'
             WHEN c_err_gpa_too_low        THEN 'GPA too low for a 500-level course'
             ELSE 'Unknown error'
           END;
  END error_text;

  -- ----------------------------------------------------------
  -- raise_error | IN p_code, IN p_detail
  -- Raises the error with the standard text followed by the detail,
  -- e.g. ORA-20103: Course is full: CS202 has 26 of 25 seats taken
  -- ----------------------------------------------------------
  PROCEDURE raise_error (p_code   IN PLS_INTEGER,
                         p_detail IN VARCHAR2 DEFAULT NULL)
  IS
  BEGIN
    RAISE_APPLICATION_ERROR(p_code,
      error_text(p_code) || CASE WHEN p_detail IS NOT NULL THEN ': ' || p_detail END);
  END raise_error;

  -- ----------------------------------------------------------
  -- set_maintenance_mode | IN p_on | rule R10
  -- ----------------------------------------------------------
  PROCEDURE set_maintenance_mode (p_on IN BOOLEAN)
  IS
  BEGIN
    g_maintenance := NVL(p_on, FALSE);
  END set_maintenance_mode;

  -- ----------------------------------------------------------
  -- is_maintenance_mode | returns BOOLEAN | rule R10
  -- ----------------------------------------------------------
  FUNCTION is_maintenance_mode RETURN BOOLEAN
  IS
  BEGIN
    RETURN g_maintenance;
  END is_maintenance_mode;
END trg_support_pkg;
/

SHOW ERRORS

-- ------------------------------------------------------------
-- Test before any trigger exists
-- ------------------------------------------------------------
SET SERVEROUTPUT ON
BEGIN
  BEGIN
    trg_support_pkg.raise_error(trg_support_pkg.c_err_course_full,
                                'CS202 has 26 of 25 seats taken');
  EXCEPTION
    WHEN OTHERS THEN
      DBMS_OUTPUT.PUT_LINE('SQLCODE = ' || SQLCODE || ' | constant = ' ||
                           trg_support_pkg.c_err_course_full ||
                           ' | match = ' ||
                           CASE WHEN SQLCODE = trg_support_pkg.c_err_course_full
                                THEN 'YES' ELSE 'NO' END);
      DBMS_OUTPUT.PUT_LINE(SQLERRM);
  END;

  BEGIN
    trg_support_pkg.raise_error(trg_support_pkg.c_err_invalid_score);
  EXCEPTION
    WHEN OTHERS THEN
      DBMS_OUTPUT.PUT_LINE('SQLCODE = ' || SQLCODE || ' | constant = ' ||
                           trg_support_pkg.c_err_invalid_score ||
                           ' | match = ' ||
                           CASE WHEN SQLCODE = trg_support_pkg.c_err_invalid_score
                                THEN 'YES' ELSE 'NO' END);
      DBMS_OUTPUT.PUT_LINE(SQLERRM);
  END;

  -- maintenance flag round trip
  DBMS_OUTPUT.PUT_LINE('Maintenance mode at start : ' ||
    CASE WHEN trg_support_pkg.is_maintenance_mode THEN 'ON' ELSE 'OFF' END);
  trg_support_pkg.set_maintenance_mode(TRUE);
  DBMS_OUTPUT.PUT_LINE('After set_maintenance_mode(TRUE) : ' ||
    CASE WHEN trg_support_pkg.is_maintenance_mode THEN 'ON' ELSE 'OFF' END);
  trg_support_pkg.set_maintenance_mode(FALSE);

  -- Assignment 5 helpers still work
  DBMS_OUTPUT.PUT_LINE('letter_grade(89.5) = ' || reg_util_pkg.letter_grade(89.5) ||
                       ' | letter_grade(NULL) is null: ' ||
                       CASE WHEN reg_util_pkg.letter_grade(NULL) IS NULL THEN 'YES' ELSE 'NO' END);
  DBMS_OUTPUT.PUT_LINE('round_score(87.3) = ' || reg_util_pkg.round_score(87.3) ||
                       ' | round_score(91.2) = ' || reg_util_pkg.round_score(91.2));
END;
/
