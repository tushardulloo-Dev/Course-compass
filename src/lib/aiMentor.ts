import { ChatConversation, ChatMessage } from '@/types';
import { supabase, getFunctionHeaders } from '@/lib/supabase';

const DAILY_MENTOR_LIMIT = 50;

interface MentorResponse {
  conversation_id: string;
  conversation_title: string | null;
  reply: string;
  source: 'ai';
}

export async function sendMentorMessage(
  conversationId: string | null,
  message: string
): Promise<MentorResponse> {
  const apiUrl = `${import.meta.env.VITE_SUPABASE_URL}/functions/v1/ai-mentor`;

  const headers = await getFunctionHeaders();

  const response = await fetch(apiUrl, {
    method: 'POST',
    headers,
    body: JSON.stringify({
      conversation_id: conversationId,
      message,
    }),
  });

  if (!response.ok) {
    let msg = `Request failed (${response.status})`;

    try {
      const body = await response.json();
      if (body?.error) msg = body.error;
    } catch {
      // keep default
    }

    throw new Error(msg);
  }

  const data = await response.json();

  if (
    !data ||
    typeof data.reply !== 'string' ||
    typeof data.conversation_id !== 'string'
  ) {
    throw new Error('Unexpected AI response shape');
  }

  return data as MentorResponse;
}

export async function fetchConversations(): Promise<ChatConversation[]> {
  const { data, error } = await supabase
    .from('chat_conversations')
    .select('id, title, created_at, updated_at')
    .order('updated_at', { ascending: false })
    .limit(30);

  if (error) throw new Error('Could not load conversations');

  return (data ?? []) as ChatConversation[];
}

export async function fetchMessages(
  conversationId: string
): Promise<ChatMessage[]> {
  const { data, error } = await supabase
    .from('chat_messages')
    .select('id, role, content, created_at')
    .eq('conversation_id', conversationId)
    .order('created_at', { ascending: true })
    .limit(200);

  if (error) throw new Error('Could not load messages');

  return (data ?? []) as ChatMessage[];
}

export async function deleteConversation(
  conversationId: string
): Promise<void> {
  const { error } = await supabase
    .from('chat_conversations')
    .delete()
    .eq('id', conversationId);

  if (error) throw new Error('Could not delete conversation');
}

export const MENTOR_DAILY_LIMIT = DAILY_MENTOR_LIMIT;
