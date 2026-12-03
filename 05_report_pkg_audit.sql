-- ===========================================
-- PACKAGE : report_pkg   (Assignment 5 package + audit_report)
-- Purpose : tuition, student transcript, course report and audit report
-- Public  : tuition_for_credits, tuition_for_student,
--           student_transcript, course_report, audit_report
-- Author  : NUMUHIRE Michelle | ID: 29131
-- ===========================================
CREATE OR REPLACE PACKAGE report_pkg
IS
  FUNCTION tuition_for_credits (p_credits IN NUMBER) RETURN NUMBER;
  FUNCTION tuition_for_student (p_student_id IN NUMBER) RETURN NUMBER;
  PROCEDURE student_transcript (p_student_id IN NUMBER);
  PROCEDURE course_report (p_department IN VARCHAR2 DEFAULT NULL);
  PROCEDURE audit_report (p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP));
END report_pkg;
/

CREATE OR REPLACE PACKAGE BODY report_pkg
IS
  -- -----------------------------------------------------------
  -- tuition_for_credits | IN p_credits | RWF amount | R10
  -- -----------------------------------------------------------
  FUNCTION tuition_for_credits (p_credits IN NUMBER) RETURN NUMBER
  IS
  BEGIN
    RETURN NVL(p_credits, 0) * reg_constants_pkg.c_tuition_per_credit;
  END tuition_for_credits;

  -- -----------------------------------------------------------
  -- tuition_for_student | IN p_student_id | RWF amount | R10
  -- Credits are counted over the student's Active enrollments and the
  -- amount comes from tuition_for_credits.
  -- -----------------------------------------------------------
  FUNCTION tuition_for_student (p_student_id IN NUMBER) RETURN NUMBER
  IS
    v_credits NUMBER;
  BEGIN
    SELECT NVL(SUM(c.credits), 0)
    INTO   v_credits
    FROM   enrollments e
           JOIN courses c ON c.course_id = e.course_id
    WHERE  e.student_id = p_student_id
    AND    e.status     = reg_constants_pkg.c_enroll_status_active;

    RETURN tuition_for_credits(v_credits);
  END tuition_for_student;

  -- -----------------------------------------------------------
  -- student_transcript | IN p_student_id
  -- One line per enrollment, then GPA, total credits and tuition.
  -- Rules: R6, R10
  -- -----------------------------------------------------------
  PROCEDURE student_transcript (p_student_id IN NUMBER)
  IS
    v_gpa     students.gpa%TYPE;
    v_credits NUMBER := 0;
  BEGIN
    SELECT gpa INTO v_gpa FROM students WHERE student_id = p_student_id;

    DBMS_OUTPUT.PUT_LINE('=== TRANSCRIPT: ' || reg_util_pkg.student_name(p_student_id) ||
                         ' (ID ' || p_student_id || ') ===');

    FOR r IN (SELECT c.course_code, c.course_name, c.credits, e.score, e.status
              FROM   enrollments e
                     JOIN courses c ON c.course_id = e.course_id
              WHERE  e.student_id = p_student_id
              ORDER  BY c.course_code)
    LOOP
      DBMS_OUTPUT.PUT_LINE(RPAD(r.course_code, 9) || RPAD(r.course_name, 34) ||
                           LPAD(NVL(TO_CHAR(r.credits), '-'), 3) || ' cr  ' ||
                           RPAD(NVL(TO_CHAR(r.score), 'Not graded'), 11) ||
                           NVL(reg_util_pkg.letter_grade(r.score), '-'));
      IF r.status = reg_constants_pkg.c_enroll_status_active THEN
        v_credits := v_credits + NVL(r.credits, 0);
      END IF;
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('GPA           : ' || NVL(TO_CHAR(v_gpa, 'FM0.00'), 'n/a'));
    DBMS_OUTPUT.PUT_LINE('Total credits : ' || v_credits);
    DBMS_OUTPUT.PUT_LINE('Tuition       : ' ||
                         reg_util_pkg.format_rwf(tuition_for_credits(v_credits)));
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      DBMS_OUTPUT.PUT_LINE('Transcript: ' || reg_util_pkg.student_name(p_student_id));
  END student_transcript;

  -- -----------------------------------------------------------
  -- course_report | IN p_department DEFAULT NULL (NULL = all)
  -- Outer explicit cursor over courses, inner cursor with a parameter
  -- over each course's enrollments. Rules: R3, R6
  -- -----------------------------------------------------------
  PROCEDURE course_report (p_department IN VARCHAR2 DEFAULT NULL)
  IS
    CURSOR c_courses IS
      SELECT c.course_id, c.course_code, c.course_name,
             i.first_name || ' ' || i.last_name AS instructor
      FROM   courses c
             JOIN departments d ON d.department_id = c.department_id
             LEFT JOIN employees i ON i.employee_id = c.instructor_id
      WHERE  p_department IS NULL
         OR  d.department_name = p_department
      ORDER  BY c.course_code;

    CURSOR c_enr (p_course_id courses.course_id%TYPE) IS
      SELECT e.score
      FROM   enrollments e
      WHERE  e.course_id = p_course_id
      AND    e.status    = reg_constants_pkg.c_enroll_status_active;

    v_course c_courses%ROWTYPE;
    v_enr    c_enr%ROWTYPE;
    v_graded NUMBER;
    v_sum    NUMBER;
    v_a NUMBER; v_b NUMBER; v_c NUMBER; v_d NUMBER; v_f NUMBER;
    t_courses NUMBER := 0;
    t_graded  NUMBER := 0;
    t_sum     NUMBER := 0;
    t_a NUMBER := 0; t_b NUMBER := 0; t_c NUMBER := 0; t_d NUMBER := 0; t_f NUMBER := 0;
  BEGIN
    DBMS_OUTPUT.PUT_LINE('=== COURSE REPORT: ' || NVL(p_department, 'All departments') || ' ===');

    OPEN c_courses;
    LOOP
      FETCH c_courses INTO v_course;
      EXIT WHEN c_courses%NOTFOUND;

      v_graded := 0; v_sum := 0;
      v_a := 0; v_b := 0; v_c := 0; v_d := 0; v_f := 0;

      OPEN c_enr(v_course.course_id);
      LOOP
        FETCH c_enr INTO v_enr;
        EXIT WHEN c_enr%NOTFOUND;
        IF v_enr.score IS NOT NULL THEN
          v_graded := v_graded + 1;
          v_sum    := v_sum + v_enr.score;
          CASE reg_util_pkg.letter_grade(v_enr.score)
            WHEN 'A' THEN v_a := v_a + 1;
            WHEN 'B' THEN v_b := v_b + 1;
            WHEN 'C' THEN v_c := v_c + 1;
            WHEN 'D' THEN v_d := v_d + 1;
            ELSE          v_f := v_f + 1;
          END CASE;
        END IF;
      END LOOP;
      CLOSE c_enr;

      DBMS_OUTPUT.PUT_LINE(v_course.course_code || ' - ' || v_course.course_name);
      DBMS_OUTPUT.PUT_LINE('  Instructor : ' || NVL(v_course.instructor, 'not assigned'));
      DBMS_OUTPUT.PUT_LINE('  Seats left : ' || reg_util_pkg.seats_left(v_course.course_id));
      DBMS_OUTPUT.PUT_LINE('  Graded     : ' || v_graded || ' | Average: ' ||
                           CASE WHEN v_graded = 0 THEN 'n/a'
                                ELSE TO_CHAR(ROUND(v_sum / v_graded, 2), 'FM990.00') END);
      DBMS_OUTPUT.PUT_LINE('  Grades     : A=' || v_a || ' B=' || v_b || ' C=' || v_c ||
                           ' D=' || v_d || ' F=' || v_f);

      t_courses := t_courses + 1;
      t_graded  := t_graded + v_graded;
      t_sum     := t_sum + v_sum;
      t_a := t_a + v_a; t_b := t_b + v_b; t_c := t_c + v_c;
      t_d := t_d + v_d; t_f := t_f + v_f;
    END LOOP;
    CLOSE c_courses;

    DBMS_OUTPUT.PUT_LINE('TOTAL (' || NVL(p_department, 'ALL DEPARTMENTS') || '): ' ||
                         t_courses || ' course(s), ' || t_graded || ' graded, average ' ||
                         CASE WHEN t_graded = 0 THEN 'n/a'
                              ELSE TO_CHAR(ROUND(t_sum / t_graded, 2), 'FM990.00') END ||
                         ' | A=' || t_a || ' B=' || t_b || ' C=' || t_c ||
                         ' D=' || t_d || ' F=' || t_f);
  END course_report;

  -- -----------------------------------------------------------
  -- audit_report | IN p_since TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP)
  -- Explicit outer cursor over the distinct enrollments that have audit
  -- rows since p_since; inner cursor with a parameter (cursor FOR loop)
  -- over their audit rows in the order they happened. Rule: R7
  -- -----------------------------------------------------------
  PROCEDURE audit_report (p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP))
  IS
    CURSOR c_enr IS
      SELECT enrollment_id, MAX(student_id) AS student_id, MAX(course_id) AS course_id
      FROM   enrollment_audit
      WHERE  changed_at >= p_since
      GROUP  BY enrollment_id
      ORDER  BY enrollment_id;

    CURSOR c_aud (p_enrollment_id enrollment_audit.enrollment_id%TYPE) IS
      SELECT action, old_status, new_status, old_score, new_score,
             old_grade, new_grade, changed_by, changed_at
      FROM   enrollment_audit
      WHERE  enrollment_id = p_enrollment_id
      AND    changed_at   >= p_since
      ORDER  BY audit_id;

    v_enr      c_enr%ROWTYPE;
    v_code     courses.course_code%TYPE;
    v_inserts  NUMBER := 0;
    v_updates  NUMBER := 0;
    v_deletes  NUMBER := 0;
  BEGIN
    DBMS_OUTPUT.PUT_LINE('=== AUDIT REPORT since ' || TO_CHAR(p_since, 'YYYY-MM-DD HH24:MI:SS') || ' ===');

    OPEN c_enr;
    LOOP
      FETCH c_enr INTO v_enr;
      EXIT WHEN c_enr%NOTFOUND;

      BEGIN
        SELECT course_code INTO v_code FROM courses WHERE course_id = v_enr.course_id;
      EXCEPTION
        WHEN NO_DATA_FOUND THEN v_code := '?';
      END;

      DBMS_OUTPUT.PUT_LINE('Enrollment ' || v_enr.enrollment_id || ' | ' ||
                           reg_util_pkg.student_name(v_enr.student_id) || ' | ' || v_code);

      FOR r IN c_aud(v_enr.enrollment_id) LOOP
        DBMS_OUTPUT.PUT_LINE(r.action ||
          ' | status ' || NVL(r.old_status, '-') || ' -> ' || NVL(r.new_status, '-') ||
          ' | score '  || NVL(TO_CHAR(r.old_score), '-') || ' -> ' || NVL(TO_CHAR(r.new_score), '-') ||
          ' | grade '  || NVL(r.old_grade, '-') || ' -> ' || NVL(r.new_grade, '-') ||
          ' | by ' || r.changed_by || ' at ' || TO_CHAR(r.changed_at, 'HH24:MI:SS'));

        CASE r.action
          WHEN 'I' THEN v_inserts := v_inserts + 1;
          WHEN 'U' THEN v_updates := v_updates + 1;
          WHEN 'D' THEN v_deletes := v_deletes + 1;
        END CASE;
      END LOOP;
    END LOOP;
    CLOSE c_enr;

    DBMS_OUTPUT.PUT_LINE('--- Reported: ' || v_inserts || ' insert(s), ' ||
                         v_updates || ' update(s), ' || v_deletes || ' delete(s) ---');
  END audit_report;
END report_pkg;
/

SHOW ERRORS
