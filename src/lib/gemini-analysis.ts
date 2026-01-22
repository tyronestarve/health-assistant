import { geminiClient } from './gemini';
import { USER_PROFILE } from './userProfile';

// @google/genai v1.x schema definition uses simple objects
export interface MealAnalysisResult {
  conclusion: '🟢 推荐吃' | '🟡 改造后建议吃' | '🔴 绝对禁止';
  reasoning: string;
  suggestions: string;
  nutritionEstimation: string;
}

const RESPONSE_SCHEMA = {
  type: 'OBJECT',
  properties: {
    conclusion: { type: 'STRING', enum: ['🟢 推荐吃', '🟡 改造后建议吃', '🔴 绝对禁止'] },
    reasoning: { type: 'STRING' },
    suggestions: { type: 'STRING' },
    nutritionEstimation: { type: 'STRING', description: "Estimated cal/protein/fat/carbs" },
  },
  required: ['conclusion', 'reasoning', 'suggestions', 'nutritionEstimation'],
};

export async function analyzeMeal(
  imageUrl: string,
  userNote?: string
): Promise<MealAnalysisResult> {
  const prompt = `
  ${USER_PROFILE}

  您好，请基于我的健康档案（上述）和上传的食物照片，分析这顿饭是否适合我吃。
  
  用户备注: ${userNote || '无'}

  请严格按照以下逻辑判决：
  1. 药物耐受模拟 (替尔泊肽): 是否会导致反胃/呕吐？
  2. 代谢生化演算: 是否会诱发高胰岛素或加重脂肪肝/血管压力？
  
  返回 JSON 格式结果。
  `;

  // Fetch image as base64 
  const imageResp = await fetch(imageUrl);
  const imageBuffer = await imageResp.arrayBuffer();
  const base64Image = Buffer.from(imageBuffer).toString('base64');

  const MODEL_ID = 'gemini-3-flash-preview';

  const response = await geminiClient.models.generateContent({
    model: MODEL_ID,
    config: {
      systemInstruction: "你是专业的数据驱动型代谢健康决策专家。",
      responseMimeType: 'application/json',
      responseSchema: RESPONSE_SCHEMA,
    },
    contents: [
      {
        role: 'user',
        parts: [
          { text: prompt },
          {
            inlineData: {
              mimeType: 'image/jpeg',
              data: base64Image
            }
          }
        ],
      },
    ],
  });

  // Access text directly from the candidate
  const text = response.candidates?.[0]?.content?.parts?.[0]?.text;

  if (text) {
    return JSON.parse(text);
  }

  throw new Error('Failed to analyze meal');
}
