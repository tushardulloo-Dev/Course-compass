import { AIRoadmap, AIRoadmapMilestone } from '@/types';

import { supabase as supabaseClient, getFunctionHeaders } from '@/lib/supabase';

interface AIRoadmapResponse {
  roadmap_id: string;
  target_career: string;
  summary: string;
  estimated_timeline: string;
  milestones: AIRoadmapMilestone[];
  source: 'ai';
}

export async function generateAIRoadmap(
  targetCareer: string,
  currentSkills: string[],
  weeklyHours: number | null
): Promise<AIRoadmapResponse> {
  const apiUrl = `${import.meta.env.VITE_SUPABASE_URL}/functions/v1/ai-roadmap`;
  const headers = await 
getFunctionHeaders();
  const response = await fetch(apiUrl, {
    method: 'POST',
    headers,
    body: JSON.stringify({ target_career: targetCareer, current_skills: currentSkills, weekly_hours: weeklyHours }),
  });

  if (!response.ok) {
    let message = `Request failed (${response.status})`;
    try {
      const body = await response.json();
      if (body?.error) message = body.error;
    } catch {
      // keep default message
    }
    throw new Error(message);
  }

  const data = await response.json();
  if (!data || typeof data.roadmap_id !== 'string' || !Array.isArray(data.milestones) || data.milestones.length === 0) {
    throw new Error('Unexpected AI response shape');
  }
  return data as AIRoadmapResponse;
}

export async function fetchSavedRoadmaps(userId: string): Promise<AIRoadmap[]> {
  const { data, error } = await supabaseClient
    .from('ai_roadmaps')
    .select('*, milestones:ai_roadmap_milestones(*)')
    .eq('user_id', userId)
    .order('created_at', { ascending: false });
  if (error) throw new Error('Could not load saved roadmaps');
  return (data ?? []) as AIRoadmap[];
}

export async function deleteSavedRoadmap(roadmapId: string): Promise<void> {
  const { error } = await supabaseClient.from('ai_roadmaps').delete().eq('id', roadmapId);
  if (error) throw new Error('Could not delete roadmap');
}

export async function toggleMilestone(milestoneId: string, completed: boolean): Promise<void> {
  const { error } = await supabaseClient
    .from('ai_roadmap_milestones')
    .update({ completed, completed_at: completed ? new Date().toISOString() : null })
    .eq('id', milestoneId);
  if (error) throw new Error('Could not update milestone');
}
