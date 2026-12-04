import { createServerClient } from "@supabase/ssr";
import { cookies } from "next/headers";
import { cache } from "react";
import { supabaseConfig } from "./config";

export const sessionClient = cache(async () => {
  const config = supabaseConfig();
  if (!config) return null;
  const cookieStore = await cookies();
  return createServerClient(config.url, config.key, {
    cookies: {
      getAll: () => cookieStore.getAll(),
      setAll: updates => {
        try {
          for (const { name, value, options } of updates) cookieStore.set(name, value, options);
        } catch {
          // Proxy handles refreshes when rendering Server Components.
        }
      },
    },
  });
});

export const administrator = cache(async () => {
  const supabase = await sessionClient();
  if (!supabase) return null;
  const { data } = await supabase.auth.getClaims();
  const claims = data?.claims;
  if (!claims?.sub) return null;
  const allowed = (process.env.ADMIN_EMAILS || "").split(",").map(email => email.trim().toLowerCase()).filter(Boolean);
  if (allowed.length && !allowed.includes(claims.email?.toLowerCase() ?? "")) return null;
  const { data: membership } = await supabase.from("admins").select("user_id").eq("user_id", claims.sub).maybeSingle();
  return membership ? supabase : null;
});
