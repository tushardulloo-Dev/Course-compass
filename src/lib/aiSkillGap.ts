import { SkillAssessment, SkillGapResponse } from '@/types';
import { supabase, getFunctionHeaders } from '@/lib/supabase';

export async function analyzeSkillGap(
  targetCareer: string,
  currentSkills: string[]
): Promise<SkillGapResponse> {
  const apiUrl = `${import.meta.env.VITE_SUPABASE_URL}/functions/v1/ai-skill-gap`;

  const headers = await getFunctionHeaders();

  const response = await fetch(apiUrl, {
    method: 'POST',
    headers,
    body: JSON.stringify({
      target_career: targetCareer,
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

  if (!data || typeof data.assessment_id !== 'string') {
    throw new Error('Unexpected AI response shape');
  }

  return data as SkillGapResponse;
}

export async function fetchSkillAssessments(
  userId: string
): Promise<SkillAssessment[]> {
  const { data, error } = await supabase
    .from('skill_assessments')
    .select('*')
    .eq('user_id', userId)
    .order('created_at', { ascending: false })
    .limit(10);

  if (error) throw new Error('Could not load skill assessments');

  return (data ?? []) as SkillAssessment[];
}

export async function deleteSkillAssessment(id: string): Promise<void> {
  const { error } = await supabase
    .from('skill_assessments')
    .delete()
    .eq('id', id);

  if (error) throw new Error('Could not delete assessment');
}
