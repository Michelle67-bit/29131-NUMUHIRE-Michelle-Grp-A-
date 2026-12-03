-- ===========================================
-- PACKAGE : reg_util_pkg
-- Purpose : shared read-only helper functions (usable inside SELECT)
-- Public  : letter_grade, round_score, student_name (2 versions),
--           seats_left (2 versions), format_rwf
-- Rules   : R3, R5, R6 (constants come from reg_constants_pkg)
-- Author  : NUMUHIRE Michelle | ID: 29131
-- ===========================================
-- OVERLOADING NOTE
--   student_name and seats_left each exist in two versions. At compile
--   time Oracle compares the number, order and data type family of the
--   actual parameters of a call with the formal parameters of every
--   version and picks the one that matches:
--     student_name(1001)            -> version 1 (one NUMBER)
--     student_name('ann', 'UWASE')  -> version 2 (two VARCHAR2)
--     seats_left(103)               -> version 1 (NUMBER)
--     seats_left('CS202')           -> version 2 (VARCHAR2)
--   Two versions that both take ONE NUMBER parameter cannot be told
--   apart (same signature, only the parameter name could differ), so
--   Oracle could not decide which one to run: a call is ambiguous and
--   the package specification itself is rejected.
-- ===========================================
CREATE OR REPLACE PACKAGE reg_util_pkg
IS
  FUNCTION letter_grade (p_score IN NUMBER) RETURN VARCHAR2;

  FUNCTION round_score (p_score IN NUMBER) RETURN NUMBER;

  FUNCTION student_name (p_student_id IN NUMBER) RETURN VARCHAR2;
  FUNCTION student_name (p_first_name IN VARCHAR2,
                         p_last_name  IN VARCHAR2) RETURN VARCHAR2;

  FUNCTION seats_left (p_course_id IN NUMBER) RETURN NUMBER;
  FUNCTION seats_left (p_course_code IN VARCHAR2) RETURN NUMBER;

  FUNCTION format_rwf (p_amount IN NUMBER) RETURN VARCHAR2;
END reg_util_pkg;
/

CREATE OR REPLACE PACKAGE BODY reg_util_pkg
IS
  -- -----------------------------------------------------------
  -- letter_grade | IN p_score | returns VARCHAR2 (A-F) or NULL | R6
  -- -----------------------------------------------------------
  FUNCTION letter_grade (p_score IN NUMBER) RETURN VARCHAR2
  IS
  BEGIN
    IF p_score IS NULL THEN
      RETURN NULL;
    END IF;
    RETURN CASE
             WHEN p_score >= reg_constants_pkg.c_grade_a_min THEN 'A'
             WHEN p_score >= reg_constants_pkg.c_grade_b_min THEN 'B'
             WHEN p_score >= reg_constants_pkg.c_grade_c_min THEN 'C'
             WHEN p_score >= reg_constants_pkg.c_grade_d_min THEN 'D'
             ELSE 'F'
           END;
  END letter_grade;

  -- -----------------------------------------------------------
  -- round_score | IN p_score | returns NUMBER (nearest 0.5) | R5
  -- -----------------------------------------------------------
  FUNCTION round_score (p_score IN NUMBER) RETURN NUMBER
  IS
  BEGIN
    IF p_score IS NULL THEN
      RETURN NULL;
    END IF;
    RETURN ROUND(p_score / reg_constants_pkg.c_score_step)
           * reg_constants_pkg.c_score_step;
  END round_score;

  -- -----------------------------------------------------------
  -- student_name (v1) | IN p_student_id | 'First Last' or 'Unknown student'
  -- -----------------------------------------------------------
  FUNCTION student_name (p_student_id IN NUMBER) RETURN VARCHAR2
  IS
    v_first students.first_name%TYPE;
    v_last  students.last_name%TYPE;
  BEGIN
    SELECT first_name, last_name
    INTO   v_first, v_last
    FROM   students
    WHERE  student_id = p_student_id;
    RETURN v_first || ' ' || v_last;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RETURN 'Unknown student';
  END student_name;

  -- -----------------------------------------------------------
  -- student_name (v2) | IN p_first_name, p_last_name | trimmed, proper case
  -- -----------------------------------------------------------
  FUNCTION student_name (p_first_name IN VARCHAR2,
                         p_last_name  IN VARCHAR2) RETURN VARCHAR2
  IS
  BEGIN
    RETURN INITCAP(TRIM(p_first_name)) || ' ' || INITCAP(TRIM(p_last_name));
  END student_name;

  -- -----------------------------------------------------------
  -- seats_left (v1) | IN p_course_id | max_students - Active enrollments,
  --                  NULL if the course does not exist | R3
  -- -----------------------------------------------------------
  FUNCTION seats_left (p_course_id IN NUMBER) RETURN NUMBER
  IS
    v_max    courses.max_students%TYPE;
    v_active NUMBER;
  BEGIN
    SELECT max_students
    INTO   v_max
    FROM   courses
    WHERE  course_id = p_course_id;

    SELECT COUNT(*)
    INTO   v_active
    FROM   enrollments
    WHERE  course_id = p_course_id
    AND    status    = reg_constants_pkg.c_enroll_status_active;

    RETURN v_max - v_active;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RETURN NULL;
  END seats_left;

  -- -----------------------------------------------------------
  -- seats_left (v2) | IN p_course_code | same result, found by code.
  -- Calls version 1 so the calculation exists only once.
  -- -----------------------------------------------------------
  FUNCTION seats_left (p_course_code IN VARCHAR2) RETURN NUMBER
  IS
    v_course_id courses.course_id%TYPE;
  BEGIN
    SELECT course_id
    INTO   v_course_id
    FROM   courses
    WHERE  UPPER(course_code) = UPPER(TRIM(p_course_code));

    RETURN seats_left(v_course_id);
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RETURN NULL;
  END seats_left;

  -- -----------------------------------------------------------
  -- format_rwf | IN p_amount | text such as 'RWF 1,500,000'
  -- -----------------------------------------------------------
  FUNCTION format_rwf (p_amount IN NUMBER) RETURN VARCHAR2
  IS
  BEGIN
    IF p_amount IS NULL THEN
      RETURN NULL;
    END IF;
    RETURN 'RWF ' || TRIM(TO_CHAR(p_amount, 'FM999,999,999,999,990'));
  END format_rwf;
END reg_util_pkg;
/

SHOW ERRORS

-- ------------------------------------------------------------
-- One query that calls every function on real rows
-- ------------------------------------------------------------
SELECT e.enrollment_id,
       e.score,
       reg_util_pkg.letter_grade(e.score)                          AS letter,
       reg_util_pkg.round_score(e.score + 0.3)                     AS rounded_plus_0_3,
       reg_util_pkg.student_name(s.student_id)                     AS name_by_id,
       reg_util_pkg.student_name('  ' || LOWER(s.first_name),
                                 UPPER(s.last_name) || ' ')        AS name_by_parts,
       reg_util_pkg.seats_left(c.course_id)                        AS seats_by_id,
       reg_util_pkg.seats_left(c.course_code)                      AS seats_by_code,
       reg_util_pkg.format_rwf(NVL(c.credits, 0) * 150000)         AS tuition_of_course
FROM   enrollments e
       JOIN students s ON s.student_id = e.student_id
       JOIN courses  c ON c.course_id  = e.course_id
ORDER  BY e.enrollment_id
FETCH FIRST 10 ROWS ONLY;
