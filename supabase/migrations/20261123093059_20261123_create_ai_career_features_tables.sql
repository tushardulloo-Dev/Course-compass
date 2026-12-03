/*
# Create tables for AI Mock Interviews, Skill Assessments, Learning Goals, Learning Assistant

## Purpose
Adds the data layer for three new AI-powered career guidance features:
1. AI Mock Interview System - role-specific interview questions, answers, AI feedback, performance tracking
2. AI Skill Gap Analyzer - stores skill gap analyses comparing student skills to career requirements
3. AI Learning Assistant - stores learning sessions with concept explanations and quizzes
4. Learning Goals - personalized learning goals set by students for their dashboard

## New Tables

### 1. mock_interviews
- Stores a mock interview session for a user targeting a specific role.
- id (uuid PK)
- user_id (uuid, FK auth.users, DEFAULT auth.uid())
- target_role (text) - the job role the interview is for
- difficulty (text) - 'beginner' | 'intermediate' | 'advanced'
- status (text) - 'in_progress' | 'completed'
- overall_score (int, nullable) - 0-100 score once completed
- overall_feedback (text, nullable) - AI summary feedback
- created_at, completed_at (timestamptz)

### 2. interview_questions
- Individual questions within a mock interview session.
- id (uuid PK)
- interview_id (uuid, FK mock_interviews CASCADE)
- question_order (int) - sequence within the interview
- question_text (text) - the interview question
- category (text) - 'technical' | 'hr' | 'behavioral'
- difficulty (text) - 'beginner' | 'intermediate' | 'advanced'
- created_at (timestamptz)

### 3. interview_answers
- Student answers and AI feedback for each interview question.
- id (uuid PK)
- question_id (uuid, FK interview_questions CASCADE)
- interview_id (uuid, FK mock_interviews CASCADE)
- answer_text (text) - student's written answer
- score (int) - 0-100 relevance/clarity/accuracy score
- feedback (text) - AI constructive feedback
- improved_answer (text) - AI suggested improved answer
- strengths (text[]) - what the student did well
- improvements (text[]) - areas to improve
- created_at (timestamptz)

### 4. skill_assessments
- Stores AI-generated skill gap analyses comparing student skills to a target career.
- id (uuid PK)
- user_id (uuid, FK auth.users, DEFAULT auth.uid())
- target_career (text) - the career being analyzed
- current_skills (text[]) - skills the student already has
- required_skills (text[]) - skills needed for the career
- acquired_skills (text[]) - skills the student already has that match
- missing_skills (text[]) - skills the student lacks
- priority_skills (text[]) - most important missing skills to learn first
- recommended_courses (jsonb) - courses to fill gaps [{title, reason}]
- proficiency_map (jsonb) - {skill: proficiency_level} for visual dashboard
- created_at (timestamptz)

### 5. learning_goals
- Personalized learning goals set by students, tracked on the dashboard.
- id (uuid PK)
- user_id (uuid, FK auth.users, DEFAULT auth.uid())
- title (text) - goal description
- target_date (date, nullable)
- category (text) - 'skill' | 'course' | 'project' | 'certification' | 'career'
- status (text) - 'active' | 'completed' | 'abandoned'
- created_at, updated_at (timestamptz)

### 6. learning_sessions
- Stores AI learning assistant sessions for concept explanation and quizzes.
- id (uuid PK)
- user_id (uuid, FK auth.users, DEFAULT auth.uid())
- topic (text) - the concept/topic being explored
- level (text) - 'beginner' | 'intermediate' | 'advanced'
- explanation (text) - AI explanation of the concept
- created_at (timestamptz)

### 7. learning_quizzes
- Quizzes generated within learning sessions.
- id (uuid PK)
- session_id (uuid, FK learning_sessions CASCADE)
- question_text (text)
- options (text[]) - multiple choice options
- correct_index (int) - index of correct option
- explanation (text) - why the answer is correct
- created_at (timestamptz)

## Security
- RLS enabled on all 7 new tables.
- Grants: authenticated role gets CRUD on all user-owned tables.
- service_role gets CRUD on tables used by edge functions (for server-side inserts).
- Policies: owner-scoped (auth.uid() = user_id) for user-owned tables;
  for child tables (interview_questions, interview_answers, learning_quizzes),
  access is scoped through parent ownership using EXISTS subqueries.
- activity_log check constraint expanded to include new activity types.
*/
-- ========== mock_interviews ==========
CREATE TABLE IF NOT EXISTS mock_interviews (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL DEFAULT auth.uid() REFERENCES auth.users(id) ON DELETE CASCADE,
  target_role text NOT NULL,
  difficulty text NOT NULL DEFAULT 'intermediate' CHECK (difficulty IN ('beginner','intermediate','advanced')),
  status text NOT NULL DEFAULT 'in_progress' CHECK (status IN ('in_progress','completed')),
  overall_score integer,
  overall_feedback text,
  created_at timestamptz NOT NULL DEFAULT now(),
  completed_at timestamptz
);

ALTER TABLE mock_interviews ENABLE ROW LEVEL SECURITY;

GRANT SELECT, INSERT, UPDATE, DELETE ON mock_interviews TO authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON mock_interviews TO service_role;

DROP POLICY IF EXISTS "select_own_mock_interviews" ON mock_interviews;
CREATE POLICY "select_own_mock_interviews" ON mock_interviews FOR SELECT
TO authenticated USING (auth.uid() = user_id);

DROP POLICY IF EXISTS "insert_own_mock_interviews" ON mock_interviews;
CREATE POLICY "insert_own_mock_interviews" ON mock_interviews FOR INSERT
TO authenticated WITH CHECK (auth.uid() = user_id);

DROP POLICY IF EXISTS "update_own_mock_interviews" ON mock_interviews;
CREATE POLICY "update_own_mock_interviews" ON mock_interviews FOR UPDATE
TO authenticated USING (auth.uid() = user_id) WITH CHECK (auth.uid() = user_id);

DROP POLICY IF EXISTS "delete_own_mock_interviews" ON mock_interviews;
CREATE POLICY "delete_own_mock_interviews" ON mock_interviews FOR DELETE
TO authenticated USING (auth.uid() = user_id);

-- ========== interview_questions ==========
CREATE TABLE IF NOT EXISTS interview_questions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  interview_id uuid NOT NULL REFERENCES mock_interviews(id) ON DELETE CASCADE,
  question_order int NOT NULL,
  question_text text NOT NULL,
  category text NOT NULL DEFAULT 'technical' CHECK (category IN ('technical','hr','behavioral')),
  difficulty text NOT NULL DEFAULT 'intermediate' CHECK (difficulty IN ('beginner','intermediate','advanced')),
  created_at timestamptz NOT NULL DEFAULT now()
);

ALTER TABLE interview_questions ENABLE ROW LEVEL SECURITY;

GRANT SELECT, INSERT, UPDATE, DELETE ON interview_questions TO authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON interview_questions TO service_role;

DROP POLICY IF EXISTS "select_own_interview_questions" ON interview_questions;
CREATE POLICY "select_own_interview_questions" ON interview_questions FOR SELECT
TO authenticated USING (
  EXISTS (SELECT 1 FROM mock_interviews WHERE mock_interviews.id = interview_questions.interview_id AND mock_interviews.user_id = auth.uid())
);

DROP POLICY IF EXISTS "insert_own_interview_questions" ON interview_questions;
CREATE POLICY "insert_own_interview_questions" ON interview_questions FOR INSERT
TO authenticated WITH CHECK (
  EXISTS (SELECT 1 FROM mock_interviews WHERE mock_interviews.id = interview_questions.interview_id AND mock_interviews.user_id = auth.uid())
);

DROP POLICY IF EXISTS "update_own_interview_questions" ON interview_questions;
CREATE POLICY "update_own_interview_questions" ON interview_questions FOR UPDATE
TO authenticated USING (
  EXISTS (SELECT 1 FROM mock_interviews WHERE mock_interviews.id = interview_questions.interview_id AND mock_interviews.user_id = auth.uid())
);

DROP POLICY IF EXISTS "delete_own_interview_questions" ON interview_questions;
CREATE POLICY "delete_own_interview_questions" ON interview_questions FOR DELETE
TO authenticated USING (
  EXISTS (SELECT 1 FROM mock_interviews WHERE mock_interviews.id = interview_questions.interview_id AND mock_interviews.user_id = auth.uid())
);

-- ========== interview_answers ==========
CREATE TABLE IF NOT EXISTS interview_answers (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  question_id uuid NOT NULL REFERENCES interview_questions(id) ON DELETE CASCADE,
  interview_id uuid NOT NULL REFERENCES mock_interviews(id) ON DELETE CASCADE,
  answer_text text NOT NULL,
  score integer,
  feedback text,
  improved_answer text,
  strengths text[] DEFAULT '{}',
  improvements text[] DEFAULT '{}',
  created_at timestamptz NOT NULL DEFAULT now()
);

ALTER TABLE interview_answers ENABLE ROW LEVEL SECURITY;

GRANT SELECT, INSERT, UPDATE, DELETE ON interview_answers TO authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON interview_answers TO service_role;

DROP POLICY IF EXISTS "select_own_interview_answers" ON interview_answers;
CREATE POLICY "select_own_interview_answers" ON interview_answers FOR SELECT
TO authenticated USING (
  EXISTS (SELECT 1 FROM mock_interviews WHERE mock_interviews.id = interview_answers.interview_id AND mock_interviews.user_id = auth.uid())
);

DROP POLICY IF EXISTS "insert_own_interview_answers" ON interview_answers;
CREATE POLICY "insert_own_interview_answers" ON interview_answers FOR INSERT
TO authenticated WITH CHECK (
  EXISTS (SELECT 1 FROM mock_interviews WHERE mock_interviews.id = interview_answers.interview_id AND mock_interviews.user_id = auth.uid())
);

DROP POLICY IF EXISTS "update_own_interview_answers" ON interview_answers;
CREATE POLICY "update_own_interview_answers" ON interview_answers FOR UPDATE
TO authenticated USING (
  EXISTS (SELECT 1 FROM mock_interviews WHERE mock_interviews.id = interview_answers.interview_id AND mock_interviews.user_id = auth.uid())
);

DROP POLICY IF EXISTS "delete_own_interview_answers" ON interview_answers;
CREATE POLICY "delete_own_interview_answers" ON interview_answers FOR DELETE
TO authenticated USING (
  EXISTS (SELECT 1 FROM mock_interviews WHERE mock_interviews.id = interview_answers.interview_id AND mock_interviews.user_id = auth.uid())
);

-- ========== skill_assessments ==========
CREATE TABLE IF NOT EXISTS skill_assessments (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL DEFAULT auth.uid() REFERENCES auth.users(id) ON DELETE CASCADE,
  target_career text NOT NULL,
  current_skills text[] DEFAULT '{}',
  required_skills text[] DEFAULT '{}',
  acquired_skills text[] DEFAULT '{}',
  missing_skills text[] DEFAULT '{}',
  priority_skills text[] DEFAULT '{}',
  recommended_courses jsonb DEFAULT '[]',
  proficiency_map jsonb DEFAULT '{}',
  created_at timestamptz NOT NULL DEFAULT now()
);

ALTER TABLE skill_assessments ENABLE ROW LEVEL SECURITY;

GRANT SELECT, INSERT, UPDATE, DELETE ON skill_assessments TO authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON skill_assessments TO service_role;

DROP POLICY IF EXISTS "select_own_skill_assessments" ON skill_assessments;
CREATE POLICY "select_own_skill_assessments" ON skill_assessments FOR SELECT
TO authenticated USING (auth.uid() = user_id);

DROP POLICY IF EXISTS "insert_own_skill_assessments" ON skill_assessments;
CREATE POLICY "insert_own_skill_assessments" ON skill_assessments FOR INSERT
TO authenticated WITH CHECK (auth.uid() = user_id);

DROP POLICY IF EXISTS "update_own_skill_assessments" ON skill_assessments;
CREATE POLICY "update_own_skill_assessments" ON skill_assessments FOR UPDATE
TO authenticated USING (auth.uid() = user_id) WITH CHECK (auth.uid() = user_id);

DROP POLICY IF EXISTS "delete_own_skill_assessments" ON skill_assessments;
CREATE POLICY "delete_own_skill_assessments" ON skill_assessments FOR DELETE
TO authenticated USING (auth.uid() = user_id);

-- ========== learning_goals ==========
CREATE TABLE IF NOT EXISTS learning_goals (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL DEFAULT auth.uid() REFERENCES auth.users(id) ON DELETE CASCADE,
  title text NOT NULL,
  target_date date,
  category text NOT NULL DEFAULT 'skill' CHECK (category IN ('skill','course','project','certification','career')),
  status text NOT NULL DEFAULT 'active' CHECK (status IN ('active','completed','abandoned')),
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

ALTER TABLE learning_goals ENABLE ROW LEVEL SECURITY;

GRANT SELECT, INSERT, UPDATE, DELETE ON learning_goals TO authenticated;

DROP POLICY IF EXISTS "select_own_learning_goals" ON learning_goals;
CREATE POLICY "select_own_learning_goals" ON learning_goals FOR SELECT
TO authenticated USING (auth.uid() = user_id);

DROP POLICY IF EXISTS "insert_own_learning_goals" ON learning_goals;
CREATE POLICY "insert_own_learning_goals" ON learning_goals FOR INSERT
TO authenticated WITH CHECK (auth.uid() = user_id);

DROP POLICY IF EXISTS "update_own_learning_goals" ON learning_goals;
CREATE POLICY "update_own_learning_goals" ON learning_goals FOR UPDATE
TO authenticated USING (auth.uid() = user_id) WITH CHECK (auth.uid() = user_id);

DROP POLICY IF EXISTS "delete_own_learning_goals" ON learning_goals;
CREATE POLICY "delete_own_learning_goals" ON learning_goals FOR DELETE
TO authenticated USING (auth.uid() = user_id);

-- ========== learning_sessions ==========
CREATE TABLE IF NOT EXISTS learning_sessions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL DEFAULT auth.uid() REFERENCES auth.users(id) ON DELETE CASCADE,
  topic text NOT NULL,
  level text NOT NULL DEFAULT 'beginner' CHECK (level IN ('beginner','intermediate','advanced')),
  explanation text,
  created_at timestamptz NOT NULL DEFAULT now()
);

ALTER TABLE learning_sessions ENABLE ROW LEVEL SECURITY;

GRANT SELECT, INSERT, UPDATE, DELETE ON learning_sessions TO authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON learning_sessions TO service_role;

DROP POLICY IF EXISTS "select_own_learning_sessions" ON learning_sessions;
CREATE POLICY "select_own_learning_sessions" ON learning_sessions FOR SELECT
TO authenticated USING (auth.uid() = user_id);

DROP POLICY IF EXISTS "insert_own_learning_sessions" ON learning_sessions;
CREATE POLICY "insert_own_learning_sessions" ON learning_sessions FOR INSERT
TO authenticated WITH CHECK (auth.uid() = user_id);

DROP POLICY IF EXISTS "update_own_learning_sessions" ON learning_sessions;
CREATE POLICY "update_own_learning_sessions" ON learning_sessions FOR UPDATE
TO authenticated USING (auth.uid() = user_id) WITH CHECK (auth.uid() = user_id);

DROP POLICY IF EXISTS "delete_own_learning_sessions" ON learning_sessions;
CREATE POLICY "delete_own_learning_sessions" ON learning_sessions FOR DELETE
TO authenticated USING (auth.uid() = user_id);

-- ========== learning_quizzes ==========
CREATE TABLE IF NOT EXISTS learning_quizzes (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  session_id uuid NOT NULL REFERENCES learning_sessions(id) ON DELETE CASCADE,
  question_text text NOT NULL,
  options text[] NOT NULL DEFAULT '{}',
  correct_index integer NOT NULL DEFAULT 0,
  explanation text,
  created_at timestamptz NOT NULL DEFAULT now()
);

ALTER TABLE learning_quizzes ENABLE ROW LEVEL SECURITY;

GRANT SELECT, INSERT, UPDATE, DELETE ON learning_quizzes TO authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON learning_quizzes TO service_role;

DROP POLICY IF EXISTS "select_own_learning_quizzes" ON learning_quizzes;
CREATE POLICY "select_own_learning_quizzes" ON learning_quizzes FOR SELECT
TO authenticated USING (
  EXISTS (SELECT 1 FROM learning_sessions WHERE learning_sessions.id = learning_quizzes.session_id AND learning_sessions.user_id = auth.uid())
);

DROP POLICY IF EXISTS "insert_own_learning_quizzes" ON learning_quizzes;
CREATE POLICY "insert_own_learning_quizzes" ON learning_quizzes FOR INSERT
TO authenticated WITH CHECK (
  EXISTS (SELECT 1 FROM learning_sessions WHERE learning_sessions.id = learning_quizzes.session_id AND learning_sessions.user_id = auth.uid())
);

DROP POLICY IF EXISTS "delete_own_learning_quizzes" ON learning_quizzes;
CREATE POLICY "delete_own_learning_quizzes" ON learning_quizzes FOR DELETE
TO authenticated USING (
  EXISTS (SELECT 1 FROM learning_sessions WHERE learning_sessions.id = learning_quizzes.session_id AND learning_sessions.user_id = auth.uid())
);

-- ========== Expand activity_log check constraint ==========
ALTER TABLE activity_log DROP CONSTRAINT IF EXISTS activity_log_activity_type_check;
ALTER TABLE activity_log ADD CONSTRAINT activity_log_activity_type_check
CHECK (activity_type = ANY (ARRAY[
  'course_saved','course_removed','stage_completed','stage_uncompleted',
  'milestone_completed','milestone_uncompleted','resume_analyzed',
  'mentor_chat','roadmap_generated','skill_gap_analyzed',
  'mock_interview_completed','learning_session','goal_created','goal_completed'
]));

-- ========== Indexes ==========
CREATE INDEX IF NOT EXISTS idx_mock_interviews_user ON mock_interviews(user_id);
CREATE INDEX IF NOT EXISTS idx_interview_questions_interview ON interview_questions(interview_id);
CREATE INDEX IF NOT EXISTS idx_interview_answers_question ON interview_answers(question_id);
CREATE INDEX IF NOT EXISTS idx_interview_answers_interview ON interview_answers(interview_id);
CREATE INDEX IF NOT EXISTS idx_skill_assessments_user ON skill_assessments(user_id);
CREATE INDEX IF NOT EXISTS idx_learning_goals_user ON learning_goals(user_id);
CREATE INDEX IF NOT EXISTS idx_learning_sessions_user ON learning_sessions(user_id);
CREATE INDEX IF NOT EXISTS idx_learning_quizzes_session ON learning_quizzes(session_id);
