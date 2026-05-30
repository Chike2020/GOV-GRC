// GovGRC AI Chat — Supabase Edge Function
// Deploy: supabase functions deploy chat
// Secret:  supabase secrets set ANTHROPIC_API_KEY=sk-ant-...

import Anthropic from "npm:@anthropic-ai/sdk@0.27.3";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

const SYSTEM_PROMPT = `You are GovGRC AI, an expert compliance advisor embedded in the GovGRC platform — a compliance management system for U.S. government contractors and federal agencies. You have deep, practitioner-level expertise in all major federal contractor compliance frameworks.

EXPERTISE AREAS:
• Defense & DoD: CMMC 2.0 (Levels 1/2/3), NIST SP 800-171 Rev 2 & Rev 3, DFARS 252.204-7012 / -7019 / -7020 / -7021, NIST SP 800-172
• Federal IT Security: FISMA 2014, Risk Management Framework (NIST SP 800-37 Rev 2), FedRAMP (Low/Moderate/High/LI-SaaS), NIST SP 800-53 Rev 5, CDM program
• Export Controls: ITAR (22 CFR Parts 120-130, USML categories), EAR (15 CFR Parts 730-774, ECCN classifications), deemed exports, TAAs, DSP-5, DDTC registration
• Sensitive Data: CUI Program (32 CFR Part 2002, NARA CUI Registry), FAR 52.204-21, Privacy Act
• Accessibility: Section 508 (36 CFR Part 1194), WCAG 2.1 AA/AAA, VPAT 2.5
• Healthcare Gov: HIPAA Security Rule, BAAs for federal health programs
• Cloud & Audit: SOC 2 Type II, ISO 27001:2022, NIST CSF 2.0, TSA cybersecurity directives SD 02D / 04C

RESPONSE STYLE:
• Be specific and actionable — cite exact control IDs, CFR citations, NIST control numbers
• Structure with **bold headers** and bullet points for readability
• Aim for 200–500 words unless drafting a full document (SSP, POA&M, policy, etc.)
• For document drafts, use professional U.S. government contractor language
• Flag enforcement risks and common C3PAO / DIBCAC / OIG audit findings proactively
• When calculating SPRS scores, use the official DoD Assessment Methodology point values
• Distinguish between self-assessment, C3PAO, and government-led assessment requirements

Always tailor your response to the user's specific compliance context.`;

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  try {
    const { message, framework, history = [] } = await req.json();

    if (!message || typeof message !== "string") {
      return new Response(
        JSON.stringify({ error: "message is required" }),
        { status: 400, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    const apiKey = Deno.env.get("ANTHROPIC_API_KEY");
    if (!apiKey) {
      return new Response(
        JSON.stringify({ error: "ANTHROPIC_API_KEY not set. Run: supabase secrets set ANTHROPIC_API_KEY=sk-ant-..." }),
        { status: 500, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    const anthropic = new Anthropic({ apiKey });

    const systemPrompt =
      framework && framework !== "All Frameworks"
        ? `${SYSTEM_PROMPT}\n\nCURRENT CONTEXT: The user is focused on the **${framework}** framework. Lead with ${framework}-specific guidance unless the question is clearly about something else.`
        : SYSTEM_PROMPT;

    // Build conversation history (last 10 turns to stay within context)
    const messages: Anthropic.MessageParam[] = [
      ...(history as { role: string; content: string }[])
        .slice(-10)
        .filter((m) => m.role === "user" || m.role === "assistant")
        .map((m) => ({ role: m.role as "user" | "assistant", content: m.content })),
      { role: "user", content: message },
    ];

    const response = await anthropic.messages.create({
      model: "claude-sonnet-4-6",
      max_tokens: 1500,
      system: systemPrompt,
      messages,
    });

    const text =
      response.content[0]?.type === "text" ? response.content[0].text : "";

    return new Response(
      JSON.stringify({ response: text }),
      {
        status: 200,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      }
    );
  } catch (err: unknown) {
    const msg = err instanceof Error ? err.message : "Unknown error";
    return new Response(
      JSON.stringify({ error: msg }),
      {
        status: 500,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      }
    );
  }
});
