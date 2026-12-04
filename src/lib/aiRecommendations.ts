import {
  Course,
  UserPreferences,
  RecommendationResult,
  AIRecommendationResponse,
} from '@/types';

import { supabase, getFunctionHeaders } from '@/lib/supabase';

const DAILY_AI_LIMIT = 20;

export async function fetchAIRecommendations(
  prefs: UserPreferences
): Promise<AIRecommendationResponse> {
  const apiUrl = `${import.meta.env.VITE_SUPABASE_URL}/functions/v1/ai-recommendations`;

  const headers = await getFunctionHeaders();

  const response = await fetch(apiUrl, {
    method: 'POST',
    headers,
    body: JSON.stringify({ preferences: prefs }),
  });

  if (!response.ok) {
    let message = `Request failed (${response.status})`;

    try {
      const body = await response.json();
      if (body?.error) message = body.error;
    } catch {
      // keep default message
    }

    const err = new Error(message) as Error & { fallback?: boolean };
    err.fallback = response.status >= 500 || response.status === 429;
    throw err;
  }

  const data = await response.json();

  if (
    !data ||
    !Array.isArray(data.recommendations) ||
    typeof data.source !== 'string'
  ) {
    throw new Error('Unexpected AI response shape');
  }

  return data as AIRecommendationResponse;
}

export async function saveRecommendations(
  userId: string,
  results: RecommendationResult[]
): Promise<void> {
  await supabase.from('recommendations').delete().eq('user_id', userId);

  if (results.length > 0) {
    await supabase.from('recommendations').insert(
      results.map((r) => ({
        user_id: userId,
        course_id: r.course.id,
        reason: r.reason,
        match_score: r.match_score,
        missing_skills: r.missing_skills,
        source: r.source,
      }))
    );
  }
}

export async function getRemainingAIRequests(userId: string): Promise<number> {
  const since = new Date(Date.now() - 24 * 60 * 60 * 1000).toISOString();

  const { count } = await supabase
    .from('ai_usage')
    .select('id', { count: 'exact', head: true })
    .eq('user_id', userId)
    .eq('feature', 'recommendations')
    .gte('created_at', since);

  return Math.max(0, DAILY_AI_LIMIT - (count ?? 0));
}
