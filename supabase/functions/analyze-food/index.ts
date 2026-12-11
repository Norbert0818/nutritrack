import { serve } from "https://deno.land/std@0.224.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const GEMINI_API_KEY = Deno.env.get("GEMINI_API_KEY")!;
const DAILY_LIMIT = 15;

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
};

serve(async (req) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  try {
    const authHeader = req.headers.get("Authorization");
    if (!authHeader) {
      return new Response(JSON.stringify({ error: "Unauthorized" }), {
        status: 401,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    const supabase = createClient(
      Deno.env.get("SUPABASE_URL")!,
      Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,
      { global: { headers: { Authorization: authHeader } } }
    );

    const { data: { user }, error: userErr } = await supabase.auth.getUser();
    if (userErr || !user) {
      return new Response(JSON.stringify({ error: "Invalid token" }), {
        status: 401,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    const startOfDay = new Date();
    startOfDay.setUTCHours(0, 0, 0, 0);

    const { count } = await supabase
      .from("ai_usage_logs")
      .select("*", { count: "exact", head: true })
      .eq("user_id", user.id)
      .gte("created_at", startOfDay.toISOString());

    if ((count ?? 0) >= DAILY_LIMIT) {
      return new Response(JSON.stringify({ error: "Daily AI limit reached" }), {
        status: 429,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    const {
      imageBase64,
      mimeType = "image/jpeg",
      plateSize = "medium",
      userHint = "",
      lang = "hu",
    } = await req.json();

    if (!imageBase64) {
      return new Response(JSON.stringify({ error: "Missing imageBase64" }), {
        status: 400,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    const langName =
      lang === "ro" ? "Romanian" : lang === "en" ? "English" : "Hungarian";

    const prompt = `Analyze this meal photo and estimate calories and macronutrients accurately.
Respond in ${langName}.
Context:
- Plate/portion size: ${plateSize}
- User note: ${userHint || "None"}

Rules:
- Break down every visible component with realistic cooked/served gram estimates.
- Account for likely cooking oil/sauce if visible or typical.
- Keep item names concise.`;

    const geminiResp = await fetch(
      `https://generativelanguage.googleapis.com/v1beta/models/gemini-3.5-flash-lite:generateContent?key=${GEMINI_API_KEY}`,
      {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({
          contents: [
            {
              parts: [
                { text: prompt },
                { inlineData: { mimeType, data: imageBase64 } },
              ],
            },
          ],
          generationConfig: {
            temperature: 0.2,
            responseMimeType: "application/json",
            responseSchema: {
              type: "OBJECT",
              properties: {
                meal_title: { type: "STRING" },
                confidence: { type: "STRING", enum: ["high", "medium", "low"] },
                total_calories: { type: "INTEGER" },
                total_protein: { type: "NUMBER" },
                total_carbs: { type: "NUMBER" },
                total_fat: { type: "NUMBER" },
                items: {
                  type: "ARRAY",
                  items: {
                    type: "OBJECT",
                    properties: {
                      name: { type: "STRING" },
                      grams: { type: "INTEGER" },
                      calories: { type: "INTEGER" },
                      protein: { type: "NUMBER" },
                      carbs: { type: "NUMBER" },
                      fat: { type: "NUMBER" },
                    },
                    required: [
                      "name",
                      "grams",
                      "calories",
                      "protein",
                      "carbs",
                      "fat",
                    ],
                  },
                },
              },
              required: [
                "meal_title",
                "confidence",
                "total_calories",
                "total_protein",
                "total_carbs",
                "total_fat",
                "items",
              ],
            },
          },
        }),
      }
    );

    if (!geminiResp.ok) {
      const errText = await geminiResp.text();
      return new Response(
        JSON.stringify({ error: "Gemini API error", details: errText }),
        {
          status: 502,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        }
      );
    }

    const geminiJson = await geminiResp.json();
    const rawText =
      geminiJson.candidates?.[0]?.content?.parts?.[0]?.text ?? "{}";
    const parsed = JSON.parse(rawText);

    await supabase.from("ai_usage_logs").insert({ user_id: user.id });

    return new Response(JSON.stringify(parsed), {
      headers: { ...corsHeaders, "Content-Type": "application/json" },
    });
  } catch (e) {
    return new Response(JSON.stringify({ error: String(e) }), {
      status: 500,
      headers: { ...corsHeaders, "Content-Type": "application/json" },
    });
  }
});