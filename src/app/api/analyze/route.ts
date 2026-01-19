import { NextResponse } from 'next/server';
import { geminiClient } from '@/lib/gemini';
import { updateSheetValues } from '@/lib/google-sheets';
import { HealthRecord } from '@/lib/types';

const SPREADSHEET_ID = '129RDhkQ-OMfADHY9uoShNsPmJ4XJrWn_f4UstRc8eRQ';

export async function POST(req: Request) {
  try {
    const { records } = await req.json() as { records: HealthRecord[] };

    if (!records || records.length === 0) {
      return NextResponse.json({ error: 'No records provided' }, { status: 400 });
    }

    // Sort records by date
    const sortedRecords = [...records].sort((a, b) => new Date(a.date).getTime() - new Date(b.date).getTime());

    // Filter records that need analysis (missing insight)
    const recordsToAnalyze = sortedRecords.filter(r => !r.insight || r.insight.trim() === '');

    if (recordsToAnalyze.length === 0) {
      return NextResponse.json({ message: 'No new records to analyze', updated: false });
    }

    // We analyze new records but provide some context (previous 2 records) if available
    // But simplicity first: just send the new rows for analysis to keep it fast
    // Or better: Send previous record for context calculation (change)
    // The prompt needs to handle JSON now.

    const prompt = `
    You are a professional health assistant.
    
    Data Log (New Entries):
    ${JSON.stringify(recordsToAnalyze, null, 2)}

    Context (Last known record before new entries):
    ${JSON.stringify(sortedRecords.find(r => r.date === recordsToAnalyze[0]?.date) ? sortedRecords[sortedRecords.indexOf(recordsToAnalyze[0]) - 1] : 'None', null, 2)}

    Task:
    Analyze each new entry row-by-row.
    Return a **JSON Array** of strings. Each string is the "Status/Analysis" + "Advisor Comment" combined.
    Format: just the insight text for that row.
    
    Example Output:
    [
      "Normal Loss (-0.3kg). Great hydration control.",
      "Fluctuation (+0.2kg). Likely dietary sodium, don't panic."
    ]

    Strict Rules:
    - **Normal Loss**: -0.1kg to -0.5kg / day.
    - **Rapid Loss**: > -1.0kg / day.
    - **Fluctuation**: Small increase.
    - **Rebound**: Large increase.
    
    Language: Chinese (Simplified)
    RETURN ONLY RAW JSON ARRAY. NO MARKDOWN BLOCK.
    `;

    const response = await geminiClient.models.generateContent({
      model: 'gemini-3-pro-preview',
      contents: [{
        role: 'user',
        parts: [{ text: prompt }]
      }],
      config: {
        temperature: 0.7,
        responseMimeType: 'application/json',
      }
    });

    const candidates = response.candidates;
    if (!candidates || !candidates[0].content?.parts?.[0].text) {
      throw new Error('No response from Gemini');
    }

    const newInsights = JSON.parse(candidates[0].content.parts[0].text) as string[];

    // Write back to Sheets
    // We need to group updates or do them one by one. Google Sheets API batchUpdate is best but updateSheetValues is simpler for now if contiguous.
    // If contiguous, we can do one write. If scattered, multiple writes.
    // Let's assume user adds data chronologically at the end usually.
    // But if he fills gaps, it's scattered.
    // Safe approach: loop and update. Not efficient for 1000 rows but fine for daily updates (1-2 rows).

    await Promise.all(recordsToAnalyze.map(async (record, index) => {
      const insight = newInsights[index] || 'Analysis failed';
      // Column J is where we write. 
      // Range: 工作表1!J{rowIndex}
      const range = `工作表1!J${record.rowIndex}`;
      await updateSheetValues(SPREADSHEET_ID, range, [[insight]]);
    }));

    return NextResponse.json({ message: 'Analysis updated', updated: true, count: recordsToAnalyze.length });

  } catch (error) {
    console.error('Gemini Analysis Error:', error);
    return NextResponse.json({ error: 'Failed to analyze data' }, { status: 500 });
  }
}
