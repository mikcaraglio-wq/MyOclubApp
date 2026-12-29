// Supabase Edge Function "send-push": sends the new notifications to the
// devices. The database calls it whenever notifications are written (see
// wake_push in 0022_notifications.sql). Setup: README.md, "Push notifications".
//
// Its secrets (Edge Functions → Secrets), never in this repository:
//   PUSH_SECRET        password shared with the database
//   VAPID_PUBLIC_KEY   the key pair that identifies this app to the
//   VAPID_PRIVATE_KEY  browsers' push services
//   VAPID_SUBJECT      address of the app, https://…

import webpush from "npm:web-push@3.6.7";
import { createClient } from "npm:@supabase/supabase-js@2";

const env = (name: string) => Deno.env.get(name) ?? "";

Deno.serve(async (req) => {
  const secret = env("PUSH_SECRET");
  if (!secret || req.headers.get("x-push-secret") !== secret) {
    return new Response("Forbidden", { status: 403 });
  }

  // Provided by Supabase: the new secret key, or the older service role key.
  const key = JSON.parse(env("SUPABASE_SECRET_KEYS") || "{}").default ??
    env("SUPABASE_SERVICE_ROLE_KEY");
  const db = createClient(env("SUPABASE_URL"), key);

  webpush.setVapidDetails(
    env("VAPID_SUBJECT"),
    env("VAPID_PUBLIC_KEY"),
    env("VAPID_PRIVATE_KEY"),
  );

  const { data, error } = await db.rpc("claim_push_notifications");
  if (error) {
    console.error(error.message);
    return new Response("Database error", { status: 500 });
  }

  let sent = 0;
  const gone: string[] = [];
  await Promise.all((data ?? []).map(async (n: Record<string, string>) => {
    try {
      await webpush.sendNotification(
        { endpoint: n.token, keys: { p256dh: n.p256dh, auth: n.auth } },
        JSON.stringify({ title: n.title, body: n.body }),
        { TTL: 24 * 60 * 60, timeout: 10000 },
      );
      sent++;
    } catch (e) {
      const status = (e as { statusCode?: number }).statusCode;
      // The app was removed or notifications were turned off on the device.
      if (status === 404 || status === 410) gone.push(n.token);
      else console.error(`Not sent (${status ?? "no answer"})`);
    }
  }));
  if (gone.length > 0) await db.rpc("drop_push_tokens", { p_tokens: gone });

  return Response.json({ sent, removed: gone.length });
});
