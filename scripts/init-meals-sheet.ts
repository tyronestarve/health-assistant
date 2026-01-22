
import { google } from 'googleapis';
import { GoogleAuth } from 'google-auth-library';

const SPREADSHEET_ID = '129RDhkQ-OMfADHY9uoShNsPmJ4XJrWn_f4UstRc8eRQ';

async function main() {
  const auth = new GoogleAuth({
    scopes: ['https://www.googleapis.com/auth/spreadsheets'],
  });

  const client = await auth.getClient();
  const sheets = google.sheets({ version: 'v4', auth: client as any });

  const metadata = await sheets.spreadsheets.get({ spreadsheetId: SPREADSHEET_ID });
  const sheetExists = metadata.data.sheets?.some(s => s.properties?.title === 'Meals');

  if (!sheetExists) {
    console.log('Creating Meals sheet...');
    await sheets.spreadsheets.batchUpdate({
      spreadsheetId: SPREADSHEET_ID,
      requestBody: {
        requests: [
          {
            addSheet: {
              properties: {
                title: 'Meals',
                gridProperties: {
                  frozenRowCount: 1,
                }
              }
            }
          }
        ]
      }
    });

    // Add Header Row
    await sheets.spreadsheets.values.update({
      spreadsheetId: SPREADSHEET_ID,
      range: 'Meals!A1:G1',
      valueInputOption: 'RAW',
      requestBody: {
        values: [['Date', 'Type', 'Time', 'Conclusion', 'Details', 'Image URL', 'Timestamp']]
      }
    });
    console.log('Meals sheet created with headers.');
  } else {
    console.log('Meals sheet already exists.');
  }
}

main().catch(console.error);
