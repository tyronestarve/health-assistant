import { GoogleGenAI } from '@google/genai';

export const geminiClient = new GoogleGenAI({
  vertexai: true,
  project: 'cloud-llm-preview1',
  location: 'global',
});

// Helper to get the model
export const getGeminiModel = (modelId: string = 'gemini-3-pro-preview') => {
  return modelId; // The SDK usage might slightly differ, usually client.models.generateContent
};
