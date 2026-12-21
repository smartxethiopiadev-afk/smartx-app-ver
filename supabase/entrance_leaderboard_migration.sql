-- Grade 12 Entrance Exam leaderboard columns.
-- Run once in Supabase Dashboard -> SQL Editor (safe to run again).
-- If you use a backup/failover Supabase project, run it there too.
ALTER TABLE public.student_progress
  ADD COLUMN IF NOT EXISTS exam_12_score integer NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS exam_12_time_seconds integer NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS exam_12_correct_count integer NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS exam_12_total_questions integer NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS exam_12_stream text,
  ADD COLUMN IF NOT EXISTS exam_12_updated_at timestamptz;

CREATE INDEX IF NOT EXISTS idx_student_progress_exam12
  ON public.student_progress (subject, exam_12_stream, exam_12_score DESC)
  WHERE record_type = 'progress' AND grade = 12 AND exam_12_score > 0;

NOTIFY pgrst, 'reload schema';
