export async function getFunctionHeaders(
  includeContentType = true
): Promise<Record<string, string>> {
  const { data: { session }, error } = await supabase.auth.getSession();

  if (error || !session?.access_token) {
    throw new Error('Please sign in to continue.');
  }

  return {
    apikey: supabaseAnonKey,
    Authorization: `Bearer ${session.access_token}`,
    ...(includeContentType ? { 'Content-Type': 'application/json' } : {}),
  };
}
