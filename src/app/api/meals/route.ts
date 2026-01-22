import { NextResponse } from 'next/server';
import { appendSheetValues } from '@/lib/google-sheets';
import { uploadImageToGCS } from '@/lib/gcs';
import { analyzeMeal } from '@/lib/gemini-analysis';
import { auth } from '@/lib/session';
import { randomUUID } from 'crypto';

const SPREADSHEET_ID = '129RDhkQ-OMfADHY9uoShNsPmJ4XJrWn_f4UstRc8eRQ';
const MEALS_SHEET_NAME = 'Meals';

export async function POST(req: Request) {
  const session = await auth();
  if (!session) return NextResponse.json({ error: 'Unauthorized' }, { status: 401 });

  try {
    const formData = await req.formData();
    const file = formData.get('file') as File;
    const type = formData.get('type') as string; // Breakfast/Lunch/Dinner
    const date = formData.get('date') as string;
    const time = formData.get('time') as string; // HH:mm
    const userNote = formData.get('note') as string;

    if (!file || !type || !date) {
      return NextResponse.json({ error: 'Missing required fields' }, { status: 400 });
    }

    // 1. Upload Image
    const filename = `${date}/${randomUUID()}.jpg`;
    const imagePath = `meals/${filename}`;
    const imageUrl = await uploadImageToGCS(file, imagePath);

    // 2. Analyze Meal
    const analysis = await analyzeMeal(imageUrl, userNote);

    // 3. Save to Sheets
    // Schema: Date | Type | Time | Conclusion | Reasoning | ImageURL | Timestamp
    const newRow = [
      date,
      type,
      time,
      analysis.conclusion,
      JSON.stringify(analysis), // Store full analysis JSON in one column for parsing later if needed, or split.
      // Let's simplify: Store Conclusion in Col D, Details in Col E.
      // Reasoning + Suggestions + Nutrition
      `${analysis.reasoning}\n\n建议: ${analysis.suggestions}\n\n估算: ${analysis.nutritionEstimation}`,
      imageUrl,
      new Date().toISOString()
    ];

    // Ensure tab exists? We assume "Meals" tab exists or we might need to create it.
    // Ideally we should check if tab exists, but `append` will throw if not.
    // For now, assume I will create the tab manually or via script. I will assume it exists for this step 
    // but I should probably create it if not.
    // Actually, I can't create tabs easily with my current helpers.
    // I will instruction the user or Try to append and see.

    await appendSheetValues(SPREADSHEET_ID, `${MEALS_SHEET_NAME}!A:G`, [newRow]);

    return NextResponse.json({
      success: true,
      analysis
    });
  } catch (error) {
    console.error('Meal API Error:', error);
    return NextResponse.json({ error: 'Failed to log meal' }, { status: 500 });
  }
}
