import {
  LearningSession,
  LearningExplanationResponse,
  LearningQuizResponse,
  LearningQuiz,
} from '@/types';

import { supabase, getFunctionHeaders } from '@/lib/supabase';

export async function explainConcept(
  topic: string,
  level: 'beginner' | 'intermediate' | 'advanced'
): Promise<LearningExplanationResponse> {
  const apiUrl = `${import.meta.env.VITE_SUPABASE_URL}/functions/v1/ai-learning-assistant`;

  const headers = await getFunctionHeaders();

  const response = await fetch(apiUrl, {
    method: 'POST',
    headers,
    body: JSON.stringify({
      action: 'explain',
      topic,
      level,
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

  if (!data || typeof data.session_id !== 'string') {
    throw new Error('Unexpected AI response shape');
  }

  return data as LearningExplanationResponse;
}

export async function generateQuiz(
  sessionId: string
): Promise<LearningQuizResponse> {
  const apiUrl = `${import.meta.env.VITE_SUPABASE_URL}/functions/v1/ai-learning-assistant`;

  const headers = await getFunctionHeaders();

  const response = await fetch(apiUrl, {
    method: 'POST',
    headers,
    body: JSON.stringify({
      action: 'generate_quiz',
      session_id: sessionId,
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

  if (!data || !Array.isArray(data.quizzes)) {
    throw new Error('Unexpected AI response shape');
  }

  return data as LearningQuizResponse;
}

export async function fetchLearningSessions(): Promise<LearningSession[]> {
  const { data, error } = await supabase
    .from('learning_sessions')
    .select('*, quizzes:learning_quizzes(*)')
    .order('created_at', { ascending: false })
    .limit(20);

  if (error) throw new Error('Could not load learning sessions');

  return (data ?? []) as LearningSession[];
}

export async function deleteLearningSession(
  sessionId: string
): Promise<void> {
  const { error } = await supabase
    .from('learning_sessions')
    .delete()
    .eq('id', sessionId);

  if (error) throw new Error('Could not delete session');
}

export async function fetchSessionQuizzes(
  sessionId: string
): Promise<LearningQuiz[]> {
  const { data, error } = await supabase
    .from('learning_quizzes')
    .select('*')
    .eq('session_id', sessionId)
    .order('created_at', { ascending: true });

  if (error) throw new Error('Could not load quizzes');

  return (data ?? []) as LearningQuiz[];
}
