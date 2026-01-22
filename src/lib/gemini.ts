import { GoogleGenAI } from '@google/genai';

export const geminiClient = new GoogleGenAI({
  vertexai: true,
  project: process.env.GOOGLE_CLOUD_PROJECT || 'mylearningproject-429903',
  location: 'global',
});

// Helper to get the model
export const getGeminiModel = (modelId: string = 'gemini-3-pro-preview') => {
  return modelId; // The SDK usage might slightly differ, usually client.models.generateContent
};
