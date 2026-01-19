// Standalone script to peek at data
// We need to use 'bun' or 'ts-node' or modify the import to run this as a script
// For simplicity, let's just make this a standalone script that duplicates the logic for testing
// because importing typescript files directly in node without setup is annoying.

const { google } = require('googleapis');
const { GoogleAuth } = require('google-auth-library');

async function testSheetAccess() {
  const spreadsheetId = '129RDhkQ-OMfADHY9uoShNsPmJ4XJrWn_f4UstRc8eRQ';
  const range = 'Sheet1!A1:Z10'; // Just peek at first 10 rows

  console.log('Authenticating...');
  const auth = new GoogleAuth({
    scopes: ['https://www.googleapis.com/auth/spreadsheets.readonly'],
    projectId: 'mylearningproject-429903',
  });

  const client = await auth.getClient();
  const sheets = google.sheets({ version: 'v4', auth: client });

  console.log('Fetching spreadsheet metadata...');
  try {
    const meta = await sheets.spreadsheets.get({
      spreadsheetId,
    });
    const sheetsMeta = meta.data.sheets;
    console.log('Sheets found:', sheetsMeta.map(s => s.properties.title));

    // Check '工作表1' again with a wider range potentially, but first let's see if there are other sheets.
    const sheetTitle = sheetsMeta[0].properties.title;

    const range = `${sheetTitle}!A1:Z10`;
    console.log(`Fetching data from range: ${range}...`);

    const response = await sheets.spreadsheets.values.get({
      spreadsheetId,
      range,
    });

    const rows = response.data.values;
    if (!rows || rows.length === 0) {
      console.log('No data found.');
      return;
    }

    console.log('Headers:', rows[0]);
    console.log('First few rows:');
    rows.slice(1).forEach((row, i) => {
      console.log(`Row ${i + 2}:`, row);
    });

  } catch (error) {
    console.error('Error:', error);
  }
}

testSheetAccess();
