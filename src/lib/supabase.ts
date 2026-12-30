import { createClient, type SupabaseClient } from '@supabase/supabase-js';
let client: SupabaseClient<any> | null = null;
export function getSupabase(){const url=process.env.NEXT_PUBLIC_SUPABASE_URL,key=process.env.NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY||process.env.NEXT_PUBLIC_SUPABASE_ANON_KEY;if(!url||!key)return null;client??=createClient<any>(url,key);return client}
