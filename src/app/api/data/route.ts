import { NextResponse } from 'next/server';
import { getSheetData } from '@/lib/google-sheets';
import { HealthRecord } from '@/lib/types';

export const dynamic = 'force-dynamic';

const SPREADSHEET_ID = '129RDhkQ-OMfADHY9uoShNsPmJ4XJrWn_f4UstRc8eRQ';

export async function GET() {
  try {
    const [weightRows, mealRows] = await Promise.all([
      getSheetData(SPREADSHEET_ID, '工作表1!C5:J1000'),
      getSheetData(SPREADSHEET_ID, 'Meals!A1:G1000').catch(() => []) // Catch if sheet doesn't exist yet
    ]);

    // Parse Meals
    // Date | Type | Time | Conclusion | Details | Image URL | Timestamp
    const meals = (mealRows || []).map(row => ({
      date: row[0],
      type: row[1],
      time: row[2],
      conclusion: row[3],
      reasoning: row[5], // Summary text is at index 5 (Index 4 is JSON)
      imageUrl: row[6],  // URL is at index 6
      timestamp: row[7]  // Timestamp is at index 7
    }));

    if (!weightRows || weightRows.length < 2) {
      return NextResponse.json({ error: 'No data found' }, { status: 404 });
    }

    const dataRows = weightRows.slice(1);
    const records: HealthRecord[] = dataRows
      .map((row, index) => {
        const date = row[0];
        const height = parseFloat(row[1]);
        const injection = row[2]; // Might be empty string
        const weight = parseFloat(row[3]);
        // row[4] is column G (empty)
        const bmi = parseFloat(row[5]);
        const bodyType = row[6];
        const insight = row[7];
        const rowIndex = index + 6;

        if (!date || isNaN(weight)) return null;

        // check if this date has any meals
        const dayMeals = meals.filter((m: any) => m.date === date);

        return {
          date,
          height: isNaN(height) ? 0 : height,
          weight,
          bmi: isNaN(bmi) ? 0 : bmi,
          injection: injection || undefined,
          bodyType,
          rowIndex,
          insight: insight || undefined,
          hasMeal: dayMeals.length > 0
        } as HealthRecord;
      })
      .filter((r): r is HealthRecord => r !== null) as HealthRecord[];

    return NextResponse.json({ records, meals });
  } catch (error) {
    console.error('API Error:', error);
    return NextResponse.json({ error: 'Failed to fetch data' }, { status: 500 });
  }
}
