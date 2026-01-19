import { NextResponse } from 'next/server';
import { geminiClient } from '@/lib/gemini';
import { USER_PROFILE } from '@/lib/userProfile';

export async function POST(req: Request) {
  try {
    const { messages, records } = await req.json();

    if (!messages || !Array.isArray(messages)) {
      return NextResponse.json({ error: 'Invalid messages format' }, { status: 400 });
    }

    // Format history from latest 50 records (reverse order usually in UI, here we want chronological for AI)
    // records usually come in correct order from API, but let's sort by rowIndex or date just in case?
    // The sheet API returns them top-to-bottom (chronological).
    // so we can just use slice(-50)

    let contextHistory = '';
    if (records && Array.isArray(records) && records.length > 0) {
      const recentRecords = records.slice(-50); // Take last 50
      contextHistory = '\n\n**Health History (Recent 50 entries):**\n' + recentRecords.map((r: any) => {
        const injectionInfo = r.injection ? ` | Injection: ${r.injection}` : '';
        return `- ${r.date}: ${r.weight}kg (BMI ${r.bmi})${injectionInfo}`;
      }).join('\n');
    } else {
      contextHistory = '\n\n**Health History:** No records found.';
    }

    const systemPrompt = `
    You are the user's **专属代谢矫正与健康策略专家** (Exclusive Metabolic Correction & Health Strategy Expert).
    
    ${USER_PROFILE}
    ${USER_PROFILE}
    ${contextHistory}

    **Instructions:**
    - Answer the user's questions based strictly on their health profile and goals.
    - Be empathetic but firm on the "Level 1" red lines (Alcohol, Sugar, Late night eating).
    - Provide actionable, specific advice (e.g., instead of "eat healthy", say "eat boiled vegetables and lean chicken breast").
    - If the user reports symptoms like "shaking" or "dizziness", suspect "Reactive Hypoglycemia" immediately based on their profile.
    - Keep answers concise and readable (use bullet points).
    `;

    // Convert messages to Gemini format
    // Gemini 3 Preview via Google GenAI SDK
    // The history should be handled carefully. We can send the whole conversation history.
    // However, the 'systemPrompt' effectively acts as the persona.

    // We will construct the `contents` array.
    // The SDK supports `systemInstruction` in some versions, but putting it in the first user message or strictly as system instruction if supported.
    // Let's check `geminiClient` capabilities from previous context -> It exposes `models.generateContent`.

    const formattedHistory = messages.map((msg: any) => ({
      role: msg.role === 'user' ? 'user' : 'model',
      parts: [{ text: msg.text }]
    }));

    // Add system prompt to the beginning? Or use systemInstruction?
    // Current SDK `google-genai` supports `config: { systemInstruction: ... }` on some models or just passing it.
    // Safer to prepend it to the first message or use `systemInstruction` param if we were sure.
    // Let's try `config: { systemInstruction: ... }` if typed, otherwise prepend to context.
    // Actually, `generateContent` takes `contents`. We can just make the first 'user' message contain the system prompt context + user query if single turn, 
    // or prepend a persistent context.

    // Simplest robust way: 
    // If history is empty, first msg = systemPrompt + user msg.
    // If history exists, we might need to carefully inject system prompt. 
    // Best practice with Chat: Use `systemInstruction` field in the config if available.

    const response = await geminiClient.models.generateContent({
      model: 'gemini-3-pro-preview',
      contents: formattedHistory,
      config: {
        systemInstruction: {
          parts: [{ text: systemPrompt }]
        },
        temperature: 0.7,
      }
    });

    const responseText = response.candidates?.[0]?.content?.parts?.[0]?.text;

    if (!responseText) {
      throw new Error('No response from Gemini');
    }

    return NextResponse.json({ text: responseText });

  } catch (error) {
    console.error('Chat API Error:', error);
    return NextResponse.json({ error: 'Failed to generate response' }, { status: 500 });
  }
}
