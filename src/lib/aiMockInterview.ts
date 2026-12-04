import {
  MockInterview,
  InterviewQuestion,
  InterviewAnswer,
  InterviewQuestionResponse,
  AnswerFeedbackResponse,
  InterviewSummaryResponse,
} from '@/types';

import { supabase, getFunctionHeaders } from '@/lib/supabase';

export async function generateInterviewQuestions(
  targetRole: string,
  difficulty: 'beginner' | 'intermediate' | 'advanced',
  currentSkills: string[]
): Promise<InterviewQuestionResponse> {
  const apiUrl = `${import.meta.env.VITE_SUPABASE_URL}/functions/v1/ai-mock-interview`;
  const headers = await getFunctionHeaders();

  const response = await fetch(apiUrl, {
    method: 'POST',
    headers,
    body: JSON.stringify({
      action: 'generate_questions',
      target_role: targetRole,
      difficulty,
      current_skills: currentSkills,
    }),
  });

  if (!response.ok) {
    let message = `Request failed (${response.status})`;
    try {
      const body = await response.json();
      if (body?.error) message = body.error;
    } catch {
      // keep default
    }
    throw new Error(message);
  }

  const data = await response.json();

  if (!data || typeof data.interview_id !== 'string' || !Array.isArray(data.questions)) {
    throw new Error('Unexpected AI response shape');
  }

  return data as InterviewQuestionResponse;
}

export async function evaluateAnswer(
  interviewId: string,
  questionId: string,
  answerText: string
): Promise<AnswerFeedbackResponse> {
  const apiUrl = `${import.meta.env.VITE_SUPABASE_URL}/functions/v1/ai-mock-interview`;
  const headers = await getFunctionHeaders();

  const response = await fetch(apiUrl, {
    method: 'POST',
    headers,
    body: JSON.stringify({
      action: 'evaluate_answer',
      interview_id: interviewId,
      question_id: questionId,
      answer_text: answerText,
    }),
  });

  if (!response.ok) {
    let message = `Request failed (${response.status})`;
    try {
      const body = await response.json();
      if (body?.error) message = body.error;
    } catch {
      // keep default
    }
    throw new Error(message);
  }

  const data = await response.json();

  if (!data || typeof data.answer_id !== 'string') {
    throw new Error('Unexpected AI response shape');
  }

  return data as AnswerFeedbackResponse;
}

export async function generateInterviewSummary(
  interviewId: string
): Promise<InterviewSummaryResponse> {
  const apiUrl = `${import.meta.env.VITE_SUPABASE_URL}/functions/v1/ai-mock-interview`;
  const headers = await getFunctionHeaders();

  const response = await fetch(apiUrl, {
    method: 'POST',
    headers,
    body: JSON.stringify({
      action: 'generate_summary',
      interview_id: interviewId,
    }),
  });

  if (!response.ok) {
    let message = `Request failed (${response.status})`;
    try {
      const body = await response.json();
      if (body?.error) message = body.error;
    } catch {
      // keep default
    }
    throw new Error(message);
  }

  const data = await response.json();

  if (!data || typeof data.overall_score !== 'number') {
    throw new Error('Unexpected AI response shape');
  }

  return data as InterviewSummaryResponse;
}

export async function fetchInterviews(): Promise<MockInterview[]> {
  const { data, error } = await supabase
    .from('mock_interviews')
    .select('*')
    .order('created_at', { ascending: false })
    .limit(20);

  if (error) throw new Error('Could not load interviews');

  return (data ?? []) as MockInterview[];
}

export async function fetchInterviewDetail(
  interviewId: string
): Promise<{ interview: MockInterview; questions: InterviewQuestion[] }> {
  const [interviewRes, questionsRes] = await Promise.all([
    supabase
      .from('mock_interviews')
      .select('*')
      .eq('id', interviewId)
      .maybeSingle(),

    supabase
      .from('interview_questions')
      .select('*, answer:interview_answers(*)')
      .eq('interview_id', interviewId)
      .order('question_order', { ascending: true }),
  ]);

  if (interviewRes.error || !interviewRes.data) {
    throw new Error('Interview not found');
  }

  if (questionsRes.error) {
    throw new Error('Could not load questions');
  }

  return {
    interview: interviewRes.data as MockInterview,
    questions: (questionsRes.data ?? []) as InterviewQuestion[],
  };
}

export async function deleteInterview(interviewId: string): Promise<void> {
  const { error } = await supabase
    .from('mock_interviews')
    .delete()
    .eq('id', interviewId);

  if (error) throw new Error('Could not delete interview');
}
