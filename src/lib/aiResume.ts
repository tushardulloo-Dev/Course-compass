import { ResumeAnalysis } from '@/types';
import {
  supabase as supabaseClient,
  getFunctionHeaders,
} from '@/lib/supabase';

export async function analyzeResume(
  file: File,
  targetRole: string
): Promise<string> {
  const apiUrl = `${import.meta.env.VITE_SUPABASE_URL}/functions/v1/ai-resume`;

  const headers = await getFunctionHeaders(false);

  const form = new FormData();
  form.append('file', file);
  form.append('target_role', targetRole);

  const response = await fetch(apiUrl, {
    method: 'POST',
    headers,
    body: form,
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

  if (!data || typeof data.analysis_id !== 'string') {
    throw new Error('Unexpected AI response shape');
  }

  return data.analysis_id;
}

export async function fetchResumeAnalyses(
  userId: string
): Promise<ResumeAnalysis[]> {
  const { data, error } = await supabaseClient
    .from('resume_analyses')
    .select('*')
    .eq('user_id', userId)
    .order('created_at', { ascending: false })
    .limit(20);

  if (error) throw new Error('Could not load resume analyses');

  return (data ?? []) as ResumeAnalysis[];
}

export async function deleteResumeAnalysis(
  id: string,
  filePath: string
): Promise<void> {
  const { error } = await supabaseClient
    .from('resume_analyses')
    .delete()
    .eq('id', id);

  if (error) throw new Error('Could not delete analysis');

  // Remove the stored PDF; storage policies scope this to the owner's folder.
  await supabaseClient.storage.from('resumes').remove([filePath]);
}
