import { createClient } from "npm:@supabase/supabase-js@2.110.0";
import { parseHTML } from "npm:linkedom@0.18.12";
import { importRevision, SOURCES } from "./worker.mjs";

const json = (value: unknown, status = 200) =>
  new Response(JSON.stringify(value), {
    status,
    headers: { "Content-Type": "application/json" },
  });

// Dedicated cron secret; never send it to Flutter or accept the publishable key.
async function sameSecret(left: string, right: string): Promise<boolean> {
  const hash = (value: string) =>
    crypto.subtle.digest("SHA-256", new TextEncoder().encode(value));
  const a = new Uint8Array(await hash(left)),
    b = new Uint8Array(await hash(right));
  let diff = a.length ^ b.length;
  for (let i = 0; i < a.length; i++) diff |= a[i] ^ b[i];
  return diff === 0;
}

export async function handler(request: Request): Promise<Response> {
  const secret = Deno.env.get("CATALOGUE_WORKER_SECRET") ?? "";
  if (
    !secret ||
    !await sameSecret(request.headers.get("x-catalogue-secret") ?? "", secret)
  ) return json({ error: "Unauthorized" }, 401);
  if (request.method !== "POST") return json({ error: "POST required" }, 405);
  const url = Deno.env.get("SUPABASE_URL"),
    key = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if (!url || !key) return json({ error: "Server configuration missing" }, 503);
  const database = createClient(url, key, {
    auth: { persistSession: false, autoRefreshToken: false },
  });
  const results: Array<{ id: string; status: string }> = [];
  async function run(source: typeof SOURCES[number]) {
    const lease = crypto.randomUUID();
    const { data, error } = await database.rpc("claim_catalogue_source", {
      p_id: source.id,
      p_lease: lease,
    });
    if (error) {
      results.push({ id: source.id, status: "database_error" });
      return;
    }
    if (!data?.length) {
      results.push({ id: source.id, status: "not_due" });
      return;
    }
    let update;
    try {
      update = await importRevision(source, data[0], parseHTML);
    } catch (error) {
      const message = error instanceof Error ? error.message : "Import failed";
      update = {
        status: /HTTP (403|429)/.test(message) ? "blocked" : "error",
        message,
      };
    }
    const result = await database.rpc("finish_catalogue_source", {
      p_id: source.id,
      p_lease: lease,
      p_update: update,
    });
    results.push({
      id: source.id,
      status: result.error || result.data !== true
        ? "save_failed"
        : update.status,
    });
  }
  // Two stores at once bounds memory and outbound work in the Edge runtime.
  for (let i = 0; i < SOURCES.length; i += 2) {
    await Promise.all(SOURCES.slice(i, i + 2).map(run));
  }
  return json(
    { results },
    results.some((item) =>
        ["database_error", "save_failed", "error"].includes(item.status)
      )
      ? 207
      : 200,
  );
}

if (import.meta.main) Deno.serve(handler);
