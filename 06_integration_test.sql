-- ============================================================
-- Phase 5 : Integration test (P1-P15)
-- Project : AUCA Registrar Module 2.0 (INSY 8311, Assignment 5)
-- One transaction, ends with ROLLBACK -> can be re-run any time.
-- Run it in a NEW session if you want to see the initialization message
-- ("registrar_pkg loaded for ...") printed by the package.
-- Author  : NUMUHIRE Michelle | ID: 29131
-- ============================================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200

DECLARE
  v_start    DATE := SYSDATE;
  v_before   NUMBER;
  v_after    NUMBER;
  v_msg      VARCHAR2(200);
  v_enr_id   enrollments.enrollment_id%TYPE;
  v_old      students.gpa%TYPE;
  v_new      students.gpa%TYPE;
  v_n        NUMBER;

  PROCEDURE show (p_label VARCHAR2, p_text VARCHAR2) IS
  BEGIN
    DBMS_OUTPUT.PUT_LINE(RPAD(p_label, 4) || ' ' || p_text);
  END show;
BEGIN
  SELECT COUNT(*) INTO v_before FROM enrollments;
  registrar_pkg.reset_session;          -- start from clean counters

  DBMS_OUTPUT.PUT_LINE('=== Test conditions ===');
  UPDATE students SET status = 'Suspended' WHERE student_id = 1049;
  UPDATE courses  SET max_students = 3     WHERE course_id  = 115;
  DBMS_OUTPUT.PUT_LINE('Student 1049 -> Suspended, course 115 -> max_students 3');

  DBMS_OUTPUT.PUT_LINE('=== Enrollments ===');
  registrar_pkg.enroll_student(1010, 103, v_msg);        show('P1', v_msg);
  registrar_pkg.enroll_student(1001, 'CS101', v_msg);    show('P2', v_msg);
  registrar_pkg.enroll_student(1016, 'CS501', v_msg);    show('P3', v_msg);
  registrar_pkg.enroll_student(1049, 104, v_msg);        show('P4', v_msg);
  registrar_pkg.enroll_student(1020, 'ENG101', v_msg);   show('P5', v_msg);
  registrar_pkg.enroll_student(1030, 'XX999', v_msg);    show('P6', v_msg);

  DBMS_OUTPUT.PUT_LINE('=== Overloaded seats_left ===');
  show('P7', 'seats_left(103) = ' || reg_util_pkg.seats_left(103) ||
             ' | seats_left(''CS202'') = ' || reg_util_pkg.seats_left('CS202'));

  DBMS_OUTPUT.PUT_LINE('=== Scores and GPA ===');
  SELECT MAX(enrollment_id) INTO v_enr_id
  FROM   enrollments
  WHERE  student_id = 1010 AND course_id = 103;

  registrar_pkg.record_score(v_enr_id, 87.3, v_msg);
  show('P8', 'Enrollment ' || v_enr_id || ': ' || v_msg);
  registrar_pkg.record_score(5, 105, v_msg);
  show('P9', v_msg);

  registrar_pkg.recalculate_gpa(1010, v_old, v_new);
  show('P10', 'GPA of 1010: ' || TO_CHAR(v_old, 'FM0.00') || ' -> ' || TO_CHAR(v_new, 'FM0.00'));

  DBMS_OUTPUT.PUT_LINE('=== Tuition ===');
  show('P11', 'Student 1001: ' || reg_util_pkg.format_rwf(report_pkg.tuition_for_student(1001)) ||
              ' | Student 1010: ' || reg_util_pkg.format_rwf(report_pkg.tuition_for_student(1010)));

  DBMS_OUTPUT.PUT_LINE('=== Session summary before ROLLBACK ===');
  registrar_pkg.print_session_summary;                  -- P12

  DBMS_OUTPUT.PUT_LINE('=== ROLLBACK ===');
  ROLLBACK;

  DBMS_OUTPUT.PUT_LINE('=== Session summary after ROLLBACK (before reset_session) ===');
  registrar_pkg.print_session_summary;                  -- README question 3

  DBMS_OUTPUT.PUT_LINE('=== reset_session ===');
  registrar_pkg.reset_session;
  registrar_pkg.print_session_summary;                  -- P13

  DBMS_OUTPUT.PUT_LINE('=== After ROLLBACK (P15) ===');
  SELECT COUNT(*) INTO v_after FROM enrollments;
  show('P15', 'Enrollments now: ' || v_after || ' (before the test: ' || v_before || ')');
  SELECT COUNT(*) INTO v_n FROM registrar_log WHERE logged_at >= v_start;
  show('P15', 'Log rows from this run: ' || v_n);
END;
/

-- P15 as plain SQL
SELECT COUNT(*) AS enrollments_after_rollback FROM enrollments;
SELECT COUNT(*) AS registrar_log_rows_total   FROM registrar_log;

-- ------------------------------------------------------------
-- P14: a private routine cannot be called from outside the package.
-- 1) remove the comment marks below, 2) run this block, 3) take the
-- screenshot of the error (PLS-00302: component 'CAN_ENROLL' must be
-- declared), 4) put the comment marks back so the script runs cleanly.
-- ------------------------------------------------------------
/*
DECLARE
  v_result VARCHAR2(40);
BEGIN
  v_result := registrar_pkg.can_enroll(1010, 103);
  DBMS_OUTPUT.PUT_LINE(v_result);
END;
/
*/
