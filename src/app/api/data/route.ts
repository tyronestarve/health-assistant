import { NextResponse } from 'next/server';
import { getSheetData } from '@/lib/google-sheets';
import { HealthRecord } from '@/lib/types';

const SPREADSHEET_ID = '129RDhkQ-OMfADHY9uoShNsPmJ4XJrWn_f4UstRc8eRQ';

export async function GET() {
  try {
    const rows = await getSheetData(SPREADSHEET_ID, '工作表1!C5:J1000');

    // So if I fetch C:J, I get:
    // 0: Date
    // 1: Height
    // 2: Injection
    // 3: Weight
    // 4: Empty (Column G)
    // 5: BMI
    // 6: Body Type
    // 7: Insight (Column J)

    if (!rows || rows.length < 2) {
      return NextResponse.json({ error: 'No data found' }, { status: 404 });
    }

    const dataRows = rows.slice(1);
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

        // fetched C5:J1000. rows[0] is C5 (Header). slice(1) removes it.
        // dataRows[0] is C6. So rowIndex for index 0 is 6.
        const rowIndex = index + 6;

        if (!date || isNaN(weight)) return null;

        return {
          date,
          height: isNaN(height) ? 0 : height,
          weight,
          bmi: isNaN(bmi) ? 0 : bmi,
          injection: injection || undefined,
          bodyType,
          rowIndex,
          insight: insight || undefined
        } as HealthRecord;
      })
      .filter((r): r is HealthRecord => r !== null) as HealthRecord[];

    return NextResponse.json({ records });
  } catch (error) {
    console.error('API Error:', error);
    return NextResponse.json({ error: 'Failed to fetch data' }, { status: 500 });
  }
}
