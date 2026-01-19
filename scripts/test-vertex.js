
const { GoogleGenAI } = require('@google/genai');

const client = new GoogleGenAI({
  vertexai: true,
  project: 'cloud-llm-preview1',
  location: 'global',
});

async function main() {
  try {
    console.log('Testing gemini-3-pro-preview...');
    const response = await client.models.generateContent({
      model: 'gemini-3-pro-preview',
      contents: [{ role: 'user', parts: [{ text: 'Hello' }] }],
    });
    console.log('Success:', response.candidates[0].content.parts[0].text);
  } catch (error) {
    console.error('Error with Gemini 3:', error.message);

    try {
      console.log('Testing gemini-1.5-flash-001...');
      const response2 = await client.models.generateContent({
        model: 'gemini-1.5-flash-001',
        contents: [{ role: 'user', parts: [{ text: 'Hello' }] }],
      });
      console.log('Success with Flash:', response2.candidates[0].content.parts[0].text);
    } catch (error2) {
      console.error('Error with Flash:', error2.message);
    }
  }
}

main();
