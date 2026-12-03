-- ===========================================
-- PACKAGE : registrar_pkg
-- Purpose : enrollment, scores and GPA (R1-R9) with session counters
-- Public  : enroll_student (2 versions), record_score,
--           recalculate_gpa, print_session_summary, reset_session
-- Private : can_enroll, log_action, reject_enrollment, session counters,
--           g_session_start, g_semester
-- Author  : NUMUHIRE Michelle | ID: 29131
-- ===========================================
CREATE OR REPLACE PACKAGE registrar_pkg
IS
  PROCEDURE enroll_student (p_student_id IN  NUMBER,
                            p_course_id  IN  NUMBER,
                            p_message    OUT VARCHAR2);

  PROCEDURE enroll_student (p_student_id  IN  NUMBER,
                            p_course_code IN  VARCHAR2,
                            p_message     OUT VARCHAR2);

  PROCEDURE record_score (p_enrollment_id IN  NUMBER,
                          p_score         IN  NUMBER,
                          p_message       OUT VARCHAR2);

  PROCEDURE recalculate_gpa (p_student_id IN  NUMBER,
                             p_old_gpa    OUT NUMBER,
                             p_new_gpa    OUT NUMBER);

  PROCEDURE print_session_summary;

  PROCEDURE reset_session;
END registrar_pkg;
/

CREATE OR REPLACE PACKAGE BODY registrar_pkg
IS
  -- ----------------------------------------------------------
  -- Private state (lives for the whole database session)
  -- ----------------------------------------------------------
  g_session_start   TIMESTAMP;
  g_semester        courses.semester%TYPE;
  g_enrolled        NUMBER := 0;
  g_rejected        NUMBER := 0;
  g_scores_saved    NUMBER := 0;
  g_scores_rejected NUMBER := 0;
  g_gpa_updates     NUMBER := 0;

  c_ok CONSTANT VARCHAR2(2) := 'OK';   -- answer of can_enroll when all rules pass

  -- ----------------------------------------------------------
  -- PRIVATE log_action
  -- Purpose : writes one row into REGISTRAR_LOG
  -- Params  : p_action IN, p_student_id IN, p_course_id IN, p_details IN
  -- Rules   : R8, R9
  -- ----------------------------------------------------------
  PROCEDURE log_action (
    p_action     IN registrar_log.action%TYPE,
    p_student_id IN registrar_log.student_id%TYPE,
    p_course_id  IN registrar_log.course_id%TYPE DEFAULT NULL,
    p_details    IN registrar_log.details%TYPE   DEFAULT NULL)
  IS
  BEGIN
    INSERT INTO registrar_log
           (log_id, action, student_id, course_id, details, logged_by, logged_at)
    VALUES (registrar_log_seq.NEXTVAL, p_action, p_student_id, p_course_id,
            SUBSTR(p_details, 1, 400), USER, SYSDATE);
  END log_action;

  -- ----------------------------------------------------------
  -- PRIVATE can_enroll
  -- Purpose : 'OK' or the first failing rule
  -- Params  : p_student_id IN, p_course_id IN
  -- Returns : VARCHAR2
  -- Rules   : R1, R2, R3, R4
  -- ----------------------------------------------------------
  FUNCTION can_enroll (
    p_student_id IN students.student_id%TYPE,
    p_course_id  IN courses.course_id%TYPE) RETURN VARCHAR2
  IS
    v_status  students.status%TYPE;
    v_gpa     students.gpa%TYPE;
    v_code    courses.course_code%TYPE;
    v_already NUMBER;
  BEGIN
    BEGIN
      SELECT status, gpa INTO v_status, v_gpa
      FROM   students WHERE student_id = p_student_id;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN RETURN 'STUDENT NOT FOUND';
    END;

    IF v_status <> reg_constants_pkg.c_status_active THEN      -- R1
      RETURN 'STUDENT NOT ACTIVE';
    END IF;

    BEGIN
      SELECT course_code INTO v_code
      FROM   courses WHERE course_id = p_course_id;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN RETURN 'COURSE NOT FOUND';
    END;

    SELECT COUNT(*) INTO v_already                              -- R2
    FROM   enrollments
    WHERE  student_id = p_student_id AND course_id = p_course_id;
    IF v_already > 0 THEN
      RETURN 'ALREADY ENROLLED';
    END IF;

    IF reg_util_pkg.seats_left(p_course_id) <= 0 THEN           -- R3
      RETURN 'COURSE FULL';
    END IF;

    IF SUBSTR(REGEXP_SUBSTR(v_code, '[0-9]+'), 1, 1) = '5'      -- R4
       AND NVL(v_gpa, 0) < reg_constants_pkg.c_min_gpa_level_500 THEN
      RETURN 'GPA TOO LOW';
    END IF;

    RETURN c_ok;
  END can_enroll;

  -- ----------------------------------------------------------
  -- PRIVATE reject_enrollment
  -- Purpose : logs a rejected enrollment, counts it, builds the message
  --           (shared by both versions of enroll_student)
  -- Params  : p_student_id IN, p_course_id IN, p_reason IN, p_message OUT,
  --           p_details IN (optional text for the log)
  -- Rules   : R8
  -- ----------------------------------------------------------
  PROCEDURE reject_enrollment (
    p_student_id IN  NUMBER,
    p_course_id  IN  NUMBER,
    p_reason     IN  VARCHAR2,
    p_message    OUT VARCHAR2,
    p_details    IN  VARCHAR2 DEFAULT NULL)
  IS
  BEGIN
    log_action(reg_constants_pkg.c_act_enroll_rejected, p_student_id, p_course_id,
               NVL(p_details, p_reason));
    g_rejected := g_rejected + 1;
    p_message  := 'Rejected: ' || p_reason;
  END reject_enrollment;

  -- ----------------------------------------------------------
  -- PUBLIC enroll_student (by course ID)
  -- Params  : p_student_id IN, p_course_id IN, p_message OUT
  -- Rules   : R1-R4 (can_enroll), R8, R9
  -- ----------------------------------------------------------
  PROCEDURE enroll_student (
    p_student_id IN  NUMBER,
    p_course_id  IN  NUMBER,
    p_message    OUT VARCHAR2)
  IS
    v_check VARCHAR2(40);
    v_code  courses.course_code%TYPE;
  BEGIN
    v_check := can_enroll(p_student_id, p_course_id);

    IF v_check = c_ok THEN
      INSERT INTO enrollments
             (enrollment_id, student_id, course_id, enrollment_date, status, grade, score)
      VALUES (enrollment_seq.NEXTVAL, p_student_id, p_course_id, SYSDATE,
              reg_constants_pkg.c_enroll_status_active, NULL, NULL);

      SELECT course_code INTO v_code FROM courses WHERE course_id = p_course_id;

      log_action(reg_constants_pkg.c_act_enroll, p_student_id, p_course_id,
                 'Enrolled in ' || v_code || ' (' || g_semester || ')');
      g_enrolled := g_enrolled + 1;
      p_message  := 'Enrolled: ' || reg_util_pkg.student_name(p_student_id) ||
                    ' in ' || v_code || ' (' || g_semester || ')';
    ELSE
      reject_enrollment(p_student_id, p_course_id, v_check, p_message);
    END IF;
  END enroll_student;

  -- ----------------------------------------------------------
  -- PUBLIC enroll_student (by course code)
  -- Params  : p_student_id IN, p_course_code IN, p_message OUT
  -- Purpose : finds the course ID, then calls the ID version so the
  --           enrollment logic exists only once
  -- ----------------------------------------------------------
  PROCEDURE enroll_student (
    p_student_id  IN  NUMBER,
    p_course_code IN  VARCHAR2,
    p_message     OUT VARCHAR2)
  IS
    v_course_id courses.course_id%TYPE;
  BEGIN
    BEGIN
      SELECT course_id INTO v_course_id
      FROM   courses
      WHERE  UPPER(course_code) = UPPER(TRIM(p_course_code));
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        reject_enrollment(p_student_id, NULL, 'COURSE NOT FOUND', p_message,
                          'COURSE NOT FOUND (' || p_course_code || ')');
        RETURN;
    END;

    enroll_student(p_student_id, v_course_id, p_message);
  END enroll_student;

  -- ----------------------------------------------------------
  -- PUBLIC record_score
  -- Params  : p_enrollment_id IN, p_score IN, p_message OUT
  -- Rules   : R5, R6, R8, R9
  -- ----------------------------------------------------------
  PROCEDURE record_score (
    p_enrollment_id IN  NUMBER,
    p_score         IN  NUMBER,
    p_message       OUT VARCHAR2)
  IS
    v_student_id enrollments.student_id%TYPE;
    v_course_id  enrollments.course_id%TYPE;
    v_old_score  enrollments.score%TYPE;
    v_score      enrollments.score%TYPE;
    v_grade      enrollments.grade%TYPE;
  BEGIN
    -- aggregates never raise NO_DATA_FOUND: a missing enrollment is
    -- detected below with SQL%ROWCOUNT
    SELECT MAX(student_id), MAX(course_id), MAX(score)
    INTO   v_student_id, v_course_id, v_old_score
    FROM   enrollments
    WHERE  enrollment_id = p_enrollment_id;

    IF p_score IS NULL
       OR p_score < reg_constants_pkg.c_score_min
       OR p_score > reg_constants_pkg.c_score_max THEN
      log_action(reg_constants_pkg.c_act_score_rejected, v_student_id, v_course_id,
                 'Enrollment ' || p_enrollment_id || ': score ' ||
                 NVL(TO_CHAR(p_score), 'NULL') || ' is outside ' ||
                 reg_constants_pkg.c_score_min || '-' || reg_constants_pkg.c_score_max);
      g_scores_rejected := g_scores_rejected + 1;
      p_message := 'Rejected: score must be between ' ||
                   reg_constants_pkg.c_score_min || ' and ' || reg_constants_pkg.c_score_max;
      RETURN;
    END IF;

    v_score := reg_util_pkg.round_score(p_score);
    v_grade := reg_util_pkg.letter_grade(v_score);

    UPDATE enrollments
    SET    score = v_score,
           grade = v_grade
    WHERE  enrollment_id = p_enrollment_id;

    IF SQL%ROWCOUNT = 0 THEN
      log_action(reg_constants_pkg.c_act_score_rejected, NULL, NULL,
                 'Enrollment ' || p_enrollment_id || ' not found');
      g_scores_rejected := g_scores_rejected + 1;
      p_message := 'Rejected: enrollment not found';
    ELSE
      log_action(reg_constants_pkg.c_act_score, v_student_id, v_course_id,
                 'Enrollment ' || p_enrollment_id || ': old score ' ||
                 NVL(TO_CHAR(v_old_score), 'none') || ', new score ' || v_score ||
                 ' (' || v_grade || ')');
      g_scores_saved := g_scores_saved + 1;
      p_message := 'Score saved: ' || RTRIM(TO_CHAR(v_score, 'FM990.9'), '.') ||
                   ' (' || v_grade || ')';
    END IF;
  END record_score;

  -- ----------------------------------------------------------
  -- PUBLIC recalculate_gpa
  -- Params  : p_student_id IN, p_old_gpa OUT, p_new_gpa OUT
  -- Rules   : R7, R8, R9
  -- ----------------------------------------------------------
  PROCEDURE recalculate_gpa (
    p_student_id IN  NUMBER,
    p_old_gpa    OUT NUMBER,
    p_new_gpa    OUT NUMBER)
  IS
    v_avg NUMBER;
  BEGIN
    SELECT gpa INTO p_old_gpa
    FROM   students
    WHERE  student_id = p_student_id;

    SELECT ROUND(AVG(score), 2) INTO v_avg
    FROM   enrollments
    WHERE  student_id = p_student_id
    AND    score IS NOT NULL;

    IF v_avg IS NULL THEN
      p_new_gpa := p_old_gpa;
      RETURN;
    END IF;

    p_new_gpa := LEAST(ROUND(v_avg / reg_constants_pkg.c_gpa_divisor, 2),
                       reg_constants_pkg.c_gpa_max);

    IF p_old_gpa IS NULL OR p_old_gpa <> p_new_gpa THEN
      UPDATE students SET gpa = p_new_gpa WHERE student_id = p_student_id;
      log_action(reg_constants_pkg.c_act_gpa_update, p_student_id, NULL,
                 'GPA changed from ' || NVL(TO_CHAR(p_old_gpa), 'none') ||
                 ' to ' || p_new_gpa);
      g_gpa_updates := g_gpa_updates + 1;
    END IF;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      p_old_gpa := NULL;
      p_new_gpa := NULL;
  END recalculate_gpa;

  -- ----------------------------------------------------------
  -- PUBLIC print_session_summary
  -- Purpose : prints the session counters and the session start time
  -- ----------------------------------------------------------
  PROCEDURE print_session_summary
  IS
  BEGIN
    DBMS_OUTPUT.PUT_LINE('=== Session summary (started ' ||
                         TO_CHAR(g_session_start, 'YYYY-MM-DD HH24:MI:SS') || ') ===');
    DBMS_OUTPUT.PUT_LINE('Enrolled         : ' || g_enrolled);
    DBMS_OUTPUT.PUT_LINE('Rejected         : ' || g_rejected);
    DBMS_OUTPUT.PUT_LINE('Scores saved     : ' || g_scores_saved);
    DBMS_OUTPUT.PUT_LINE('Scores rejected  : ' || g_scores_rejected);
    DBMS_OUTPUT.PUT_LINE('GPA updates      : ' || g_gpa_updates);
  END print_session_summary;

  -- ----------------------------------------------------------
  -- PUBLIC reset_session
  -- Purpose : sets every counter back to zero
  -- ----------------------------------------------------------
  PROCEDURE reset_session
  IS
  BEGIN
    g_enrolled        := 0;
    g_rejected        := 0;
    g_scores_saved    := 0;
    g_scores_rejected := 0;
    g_gpa_updates     := 0;
  END reset_session;

-- ------------------------------------------------------------
-- Initialization section: runs once per session, on the first
-- reference to the package
-- ------------------------------------------------------------
BEGIN
  g_session_start := SYSTIMESTAMP;

  SELECT MAX(semester) INTO g_semester FROM courses;

  DBMS_OUTPUT.PUT_LINE('registrar_pkg loaded for ' || g_semester);
END registrar_pkg;
/

SHOW ERRORS
