import { NextResponse } from 'next/server';
import { getSheetData, appendSheetValues } from '@/lib/google-sheets';
import { auth } from '@/lib/session';

const SPREADSHEET_ID = '129RDhkQ-OMfADHY9uoShNsPmJ4XJrWn_f4UstRc8eRQ';
const SHEET_NAME = '工作表1';

export async function POST(req: Request) {
  const session = await auth();
  if (!session) return NextResponse.json({ error: 'Unauthorized' }, { status: 401 });

  try {
    const { date, weight } = await req.json();

    if (!date || !weight) {
      return NextResponse.json({ error: 'Missing date or weight' }, { status: 400 });
    }

    // 1. Check if date already exists
    // We fetch current data to check duplicates. 
    // Optimization: We could maintain a cache or specific query, but for <1000 rows fetching is fast enough.
    const rows = await getSheetData(SPREADSHEET_ID, `${SHEET_NAME}!C:J`) || [];
    const dateIndex = rows.findIndex(row => row[0] === date);

    if (dateIndex !== -1) {
      // User requested NO overwrite.
      return NextResponse.json({
        error: 'Weight for this date already exists.',
        code: 'DUPLICATE_DATE'
      }, { status: 409 });
    }

    // 2. Append new row
    // Schema: Date | Height | Injection | Weight | Empty | BMI | BodyType | Insight
    //        C    | D      | E         | F      | G     | H   | I        | J

    // We need to calculate BMI if Height is known. 
    // Let's try to find the latest height from previous records.
    let height = 0;
    for (let i = rows.length - 1; i >= 0; i--) {
      const h = parseFloat(rows[i][1]);
      if (!isNaN(h) && h > 0) {
        height = h;
        break;
      }
    }

    // Default fallback if no height found (though unlikely for existing user)
    if (height === 0) height = 175; // strict fallback just in case to avoid div/0

    const bmi = (weight / ((height / 100) ** 2)).toFixed(1);

    const newRow = [
      date,
      height.toString(),
      '', // Injection (Manual entry usually doesn't include injection, can be added later if needed)
      weight.toString(),
      '', // Column G empty
      bmi,
      '', // Body Type (Can be calc or left empty)
      ''  // Insight
    ];

    await appendSheetValues(SPREADSHEET_ID, `${SHEET_NAME}!C:J`, [newRow]);

    return NextResponse.json({ success: true, message: 'Weight added' });
  } catch (error) {
    console.error('Weight API Error:', error);
    return NextResponse.json({ error: 'Failed to add weight' }, { status: 500 });
  }
}
