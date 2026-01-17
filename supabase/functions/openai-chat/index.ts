// Setup type definitions for built-in Supabase Runtime APIs
import "jsr:@supabase/functions-js/edge-runtime.d.ts"

const OPENAI_API_KEY = Deno.env.get("OPENAI_API_KEY");

Deno.serve(async (req) => {
  // Handle CORS
  if (req.method === "OPTIONS") {
    return new Response(null, {
      headers: {
        "Access-Control-Allow-Origin": "*",
        "Access-Control-Allow-Methods": "POST, OPTIONS",
        "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
      },
    });
  }

  try {
    // Check if API key is set
    if (!OPENAI_API_KEY) {
      return new Response(
        JSON.stringify({
          error: "خطأ في API Key: يرجى التحقق من إعدادات Supabase Edge Function وتأكد من وجود OPENAI_API_KEY في متغيرات البيئة."
        }),
        {
          status: 500,
          headers: { "Content-Type": "application/json", "Access-Control-Allow-Origin": "*" },
        }
      );
    }

    // Parse request body
    const { message, language, history } = await req.json();

    if (!message || typeof message !== "string") {
      return new Response(
        JSON.stringify({ error: "Message is required" }),
        {
          status: 400,
          headers: { "Content-Type": "application/json", "Access-Control-Allow-Origin": "*" },
        }
      );
    }

    // Build messages array from history and current message
    const messages: Array<{ role: string; content: string }> = [];
    
    // Add system message based on language
    const systemMessage = language === "ar"
      ? "أنت مساعد ذكي ومفيد. أجب بالعربية بطريقة واضحة ومهذبة."
      : "You are a helpful and intelligent assistant. Respond in English in a clear and polite manner.";

    messages.push({ role: "system", content: systemMessage });

    // Add conversation history if available
    if (history && Array.isArray(history)) {
      for (const item of history) {
        if (item.role && item.content) {
          messages.push({ role: item.role, content: item.content });
        }
      }
    }

    // Add current user message
    messages.push({ role: "user", content: message });

    // Call OpenAI API
    const response = await fetch("https://api.openai.com/v1/chat/completions", {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
        "Authorization": `Bearer ${OPENAI_API_KEY}`,
      },
      body: JSON.stringify({
        model: "gpt-3.5-turbo",
        messages: messages,
        temperature: 0.7,
        max_tokens: 500,
      }),
    });

    if (!response.ok) {
      const errorData = await response.text();
      console.error("OpenAI API Error:", errorData);
      
      let errorMessage = "خطأ في الاتصال بـ OpenAI API";
      if (response.status === 401) {
        errorMessage = "خطأ في API Key: يرجى التحقق من إعدادات Supabase Edge Function وتأكد من وجود OPENAI_API_KEY في متغيرات البيئة.";
      } else if (response.status === 429) {
        errorMessage = "تم تجاوز الحد المسموح. يرجى المحاولة لاحقاً.";
      } else if (response.status === 500) {
        errorMessage = "خطأ في خادم OpenAI. يرجى المحاولة لاحقاً.";
      }

      return new Response(
        JSON.stringify({ error: errorMessage }),
        {
          status: response.status,
          headers: { "Content-Type": "application/json", "Access-Control-Allow-Origin": "*" },
        }
      );
    }

    const data = await response.json();

    // Extract the response text
    const responseText = data.choices?.[0]?.message?.content || "لا يمكنني إيجاد رد.";

    return new Response(
      JSON.stringify({ response: responseText }),
      {
        status: 200,
        headers: {
          "Content-Type": "application/json",
          "Access-Control-Allow-Origin": "*",
        },
      }
    );
  } catch (error) {
    console.error("Edge Function Error:", error);
    return new Response(
      JSON.stringify({
        error: `خطأ غير متوقع: ${error instanceof Error ? error.message : String(error)}`
      }),
      {
        status: 500,
        headers: { "Content-Type": "application/json", "Access-Control-Allow-Origin": "*" },
      }
    );
  }
});
