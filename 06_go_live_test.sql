-- ============================================================
-- Phase 5 : Go-Live test (G1-G18)
-- Project : Guarding the Registrar Data - Triggers (INSY 8311, Assignment 6)
-- Plain SQL statements only (the registrar_pkg procedures are NOT used):
-- the point is to prove the rules hold when someone bypasses the module.
-- One transaction, ends with ROLLBACK -> can be re-run any time.
-- Author  : NUMUHIRE Michelle | ID: 29131
-- ============================================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200

DECLARE
  v_start     TIMESTAMP := SYSTIMESTAMP;
  v_new_sid   students.student_id%TYPE;
  v_g5_id     enrollments.enrollment_id%TYPE;
  v_n         NUMBER;
  v_first     students.first_name%TYPE;
  v_last      students.last_name%TYPE;
  v_email     students.email%TYPE;
  v_status    students.status%TYPE;
  v_score     enrollments.score%TYPE;
  v_grade     enrollments.grade%TYPE;
  v_date      enrollments.enrollment_date%TYPE;
  v_mismatch  NUMBER;
  v_max       courses.max_students%TYPE;

  PROCEDURE say (p_label VARCHAR2, p_result VARCHAR2, p_text VARCHAR2 DEFAULT NULL) IS
  BEGIN
    DBMS_OUTPUT.PUT_LINE(RPAD(p_label, 4) || RPAD(p_result, 6) || p_text);
  END say;

  -- an expected-error test passes only when SQLCODE equals the constant
  PROCEDURE check_error (p_label VARCHAR2, p_expected PLS_INTEGER) IS
  BEGIN
    IF SQLCODE = p_expected THEN
      say(p_label, 'PASS', SQLERRM);
    ELSE
      say(p_label, 'FAIL', SQLERRM);
    END IF;
  END check_error;
BEGIN
  SELECT NVL(MAX(student_id), 0) + 1 INTO v_new_sid FROM students;

  -- G1: UPDATE enrollments SET score = score  (re-derives every grade)
  BEGIN
    UPDATE enrollments SET score = score WHERE score IS NOT NULL;
    v_n := SQL%ROWCOUNT;
    SELECT COUNT(*) INTO v_mismatch
    FROM   enrollments e
    WHERE  e.score IS NOT NULL
    AND   (e.grade IS NULL
           OR e.grade <> CASE WHEN e.score >= 90 THEN 'A' WHEN e.score >= 80 THEN 'B'
                              WHEN e.score >= 70 THEN 'C' WHEN e.score >= 60 THEN 'D'
                              ELSE 'F' END);
    say('G1', CASE WHEN v_mismatch = 0 THEN 'PASS' ELSE 'FAIL' END,
        v_n || ' rows updated; grade mismatches now: ' || v_mismatch);
  EXCEPTION WHEN OTHERS THEN say('G1', 'FAIL', SQLERRM);
  END;

  -- G2: messy student, no status
  BEGIN
    INSERT INTO students (student_id, first_name, last_name, email)
    VALUES (v_new_sid, ' jane ', ' DOE', 'Jane.Doe@Email.com');
    SELECT first_name, last_name, email, status
    INTO   v_first, v_last, v_email, v_status
    FROM   students WHERE student_id = v_new_sid;
    say('G2', CASE WHEN v_first = 'Jane' AND v_last = 'Doe'
                    AND v_email = 'jane.doe@email.com' AND v_status = 'Active'
                   THEN 'PASS' ELSE 'FAIL' END,
        'Stored as ' || v_first || ' / ' || v_last || ' / ' || v_email || ' / ' || v_status);
  EXCEPTION WHEN OTHERS THEN say('G2', 'FAIL', SQLERRM);
  END;

  -- G3: invalid e-mail
  BEGIN
    INSERT INTO students (student_id, first_name, last_name, email)
    VALUES (v_new_sid + 1, 'John', 'Doe', 'jane.doe-at-email');
    say('G3', 'FAIL', 'no error raised');
  EXCEPTION WHEN OTHERS THEN check_error('G3', trg_support_pkg.c_err_invalid_student);
  END;

  -- G4: invalid status
  BEGIN
    UPDATE students SET status = 'Expelled' WHERE student_id = 1001;
    say('G4', 'FAIL', 'no error raised');
  EXCEPTION WHEN OTHERS THEN check_error('G4', trg_support_pkg.c_err_invalid_student);
  END;

  -- G5: enrollment without date and status
  BEGIN
    INSERT INTO enrollments (enrollment_id, student_id, course_id)
    VALUES (enrollment_seq.NEXTVAL, 1010, 103)
    RETURNING enrollment_id INTO v_g5_id;
    SELECT status, enrollment_date INTO v_status, v_date
    FROM   enrollments WHERE enrollment_id = v_g5_id;
    say('G5', CASE WHEN v_status = 'Active' AND TRUNC(v_date) = TRUNC(SYSDATE)
                   THEN 'PASS' ELSE 'FAIL' END,
        'Enrollment ' || v_g5_id || ' inserted, status ' || v_status ||
        ', date ' || TO_CHAR(v_date, 'YYYY-MM-DD'));
  EXCEPTION WHEN OTHERS THEN say('G5', 'FAIL', SQLERRM);
  END;

  -- G6: 500-level course, GPA too low
  BEGIN
    INSERT INTO enrollments (enrollment_id, student_id, course_id)
    VALUES (enrollment_seq.NEXTVAL, 1016, 110);
    say('G6', 'FAIL', 'no error raised');
  EXCEPTION WHEN OTHERS THEN check_error('G6', trg_support_pkg.c_err_gpa_too_low);
  END;

  -- G7: suspending a student drops the Active enrollments
  BEGIN
    UPDATE students SET status = 'Suspended' WHERE student_id = 1049;
    SELECT COUNT(*) INTO v_n
    FROM   enrollments WHERE student_id = 1049 AND status = 'Dropped';
    say('G7', CASE WHEN v_n >= 1 THEN 'PASS' ELSE 'FAIL' END,
        v_n || ' enrollment(s) of student 1049 are Dropped');
  EXCEPTION WHEN OTHERS THEN say('G7', 'FAIL', SQLERRM);
  END;

  -- G8: suspended student cannot enroll
  BEGIN
    INSERT INTO enrollments (enrollment_id, student_id, course_id)
    VALUES (enrollment_seq.NEXTVAL, 1049, 105);
    say('G8', 'FAIL', 'no error raised');
  EXCEPTION WHEN OTHERS THEN check_error('G8', trg_support_pkg.c_err_student_not_active);
  END;

  -- G9: lower the capacity of course 115 to 3 (allowed)
  BEGIN
    UPDATE courses SET max_students = 3 WHERE course_id = 115;
    SELECT COUNT(*) INTO v_n FROM enrollments WHERE course_id = 115 AND status = 'Active';
    say('G9', 'PASS', 'max_students set to 3 (Active enrollments: ' || v_n || ')');
  EXCEPTION WHEN OTHERS THEN say('G9', 'FAIL', SQLERRM);
  END;

  -- G10: course 115 is full, insert is undone
  BEGIN
    INSERT INTO enrollments (enrollment_id, student_id, course_id)
    VALUES (enrollment_seq.NEXTVAL, 1020, 115);
    say('G10', 'FAIL', 'no error raised');
  EXCEPTION WHEN OTHERS THEN
    check_error('G10', trg_support_pkg.c_err_course_full);
    SELECT COUNT(*) INTO v_n FROM enrollments WHERE student_id = 1020 AND course_id = 115;
    say('G10', CASE WHEN v_n = 0 THEN 'PASS' ELSE 'FAIL' END,
        'rows of student 1020 in course 115 after the error: ' || v_n);
  END;

  -- G11: capacity below the current number of Active enrollments
  BEGIN
    UPDATE courses SET max_students = 2 WHERE course_id = 115;
    say('G11', 'FAIL', 'no error raised');
  EXCEPTION WHEN OTHERS THEN check_error('G11', trg_support_pkg.c_err_capacity_too_low);
  END;

  -- G12: score 87.3 on the G5 enrollment
  BEGIN
    UPDATE enrollments SET score = 87.3 WHERE enrollment_id = v_g5_id;
    SELECT score, grade INTO v_score, v_grade
    FROM   enrollments WHERE enrollment_id = v_g5_id;
    say('G12', CASE WHEN v_score = 87.5 AND v_grade = 'B' THEN 'PASS' ELSE 'FAIL' END,
        'Stored as ' || v_score || ', grade ' || v_grade);
  EXCEPTION WHEN OTHERS THEN say('G12', 'FAIL', SQLERRM);
  END;

  -- G13: score above 100
  BEGIN
    UPDATE enrollments SET score = 105 WHERE enrollment_id = 5;
    say('G13', 'FAIL', 'no error raised');
  EXCEPTION WHEN OTHERS THEN check_error('G13', trg_support_pkg.c_err_invalid_score);
  END;

  -- G14: grade changed on its own
  BEGIN
    UPDATE enrollments SET grade = 'A' WHERE enrollment_id = 5;
    say('G14', 'FAIL', 'no error raised');
  EXCEPTION WHEN OTHERS THEN check_error('G14', trg_support_pkg.c_err_grade_change);
  END;

  -- G15: delete a course that has enrollments
  BEGIN
    DELETE FROM courses WHERE course_id = 101;
    say('G15', 'FAIL', 'no error raised');
  EXCEPTION WHEN OTHERS THEN check_error('G15', trg_support_pkg.c_err_course_in_use);
  END;

  -- G16: maintenance mode on, delete an enrollment, mode off
  BEGIN
    trg_support_pkg.set_maintenance_mode(TRUE);
    DELETE FROM enrollments
    WHERE  enrollment_id = (SELECT MAX(enrollment_id) FROM enrollments);
    trg_support_pkg.set_maintenance_mode(FALSE);
    say('G16', 'FAIL', 'no error raised');
  EXCEPTION WHEN OTHERS THEN
    trg_support_pkg.set_maintenance_mode(FALSE);
    check_error('G16', trg_support_pkg.c_err_maintenance_mode);
  END;

  -- G17: audit rows of this run, per action
  DBMS_OUTPUT.PUT_LINE('--- G17: ENROLLMENT_AUDIT rows for this run ---');
  FOR r IN (SELECT action, COUNT(*) AS n
            FROM   enrollment_audit
            WHERE  changed_at >= v_start
            GROUP  BY action
            ORDER  BY action)
  LOOP
    DBMS_OUTPUT.PUT_LINE('G17 ' || r.action || ' = ' || r.n);
  END LOOP;

  -- audit report before the end
  report_pkg.audit_report(p_since => v_start);

  ROLLBACK;

  -- G18: the data is back to its original state
  DBMS_OUTPUT.PUT_LINE('--- G18: after ROLLBACK ---');
  SELECT COUNT(*) INTO v_n FROM enrollments;
  DBMS_OUTPUT.PUT_LINE('G18 enrollments : ' || v_n);
  SELECT COUNT(*) INTO v_n FROM students;
  DBMS_OUTPUT.PUT_LINE('G18 students    : ' || v_n);
  SELECT max_students INTO v_max FROM courses WHERE course_id = 115;
  DBMS_OUTPUT.PUT_LINE('G18 course 115 max_students : ' || v_max);
  SELECT COUNT(*) INTO v_n FROM enrollment_audit WHERE changed_at >= v_start;
  DBMS_OUTPUT.PUT_LINE('G18 audit rows from this run : ' || v_n);
END;
/

-- G18 as plain SQL
SELECT (SELECT COUNT(*) FROM enrollments)                          AS enrollments,
       (SELECT COUNT(*) FROM students)                             AS students,
       (SELECT max_students FROM courses WHERE course_id = 115)    AS course_115_seats,
       (SELECT COUNT(*) FROM enrollment_audit)                     AS audit_rows_total
FROM   dual;
