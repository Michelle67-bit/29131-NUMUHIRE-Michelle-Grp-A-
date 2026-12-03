-- ===========================================
-- PACKAGE : reg_constants_pkg  (specification only)
-- Purpose : every fixed value of the Registrar Module, defined once
-- Public  : c_grade_a_min, c_grade_b_min, c_grade_c_min, c_grade_d_min,
--           c_pass_mark, c_score_min, c_score_max, c_score_step,
--           c_gpa_divisor, c_gpa_max, c_min_gpa_level_500,
--           c_tuition_per_credit, c_status_active, c_enroll_status_active,
--           c_act_enroll, c_act_enroll_rejected, c_act_score,
--           c_act_score_rejected, c_act_gpa_update
-- Rules   : R4, R5, R6, R7, R8, R10
-- Author  : NUMUHIRE Michelle | ID: 29131
-- ===========================================
CREATE OR REPLACE PACKAGE reg_constants_pkg
IS
  -- Letter grade lower bounds (R6)
  c_grade_a_min          CONSTANT NUMBER := 90;
  c_grade_b_min          CONSTANT NUMBER := 80;
  c_grade_c_min          CONSTANT NUMBER := 70;
  c_grade_d_min          CONSTANT NUMBER := 60;
  c_pass_mark            CONSTANT NUMBER := 60;

  -- Score range and rounding step (R5)
  c_score_min            CONSTANT NUMBER := 0;
  c_score_max            CONSTANT NUMBER := 100;
  c_score_step           CONSTANT NUMBER := 0.5;

  -- GPA (R7) and 500-level requirement (R4)
  c_gpa_divisor          CONSTANT NUMBER := 25;
  c_gpa_max              CONSTANT NUMBER := 4;
  c_min_gpa_level_500    CONSTANT NUMBER := 3.0;

  -- Tuition (R10)
  c_tuition_per_credit   CONSTANT NUMBER := 150000;

  -- Status values
  c_status_active        CONSTANT VARCHAR2(10) := 'Active';   -- students.status
  c_enroll_status_active CONSTANT VARCHAR2(10) := 'Active';   -- enrollments.status

  -- Log action names (R8)
  c_act_enroll           CONSTANT VARCHAR2(30) := 'ENROLL';
  c_act_enroll_rejected  CONSTANT VARCHAR2(30) := 'ENROLL_REJECTED';
  c_act_score            CONSTANT VARCHAR2(30) := 'SCORE';
  c_act_score_rejected   CONSTANT VARCHAR2(30) := 'SCORE_REJECTED';
  c_act_gpa_update       CONSTANT VARCHAR2(30) := 'GPA_UPDATE';
END reg_constants_pkg;
/

SHOW ERRORS

-- Proof that the constants are readable from SQL and PL/SQL
BEGIN
  DBMS_OUTPUT.PUT_LINE('Tuition per credit : ' || reg_constants_pkg.c_tuition_per_credit);
  DBMS_OUTPUT.PUT_LINE('Min GPA for 500    : ' || reg_constants_pkg.c_min_gpa_level_500);
END;
/
