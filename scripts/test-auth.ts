
import { google } from 'googleapis';

async function testAuth() {
  console.log('Testing ADC...');
  try {
    const auth = new google.auth.GoogleAuth({
      scopes: ['https://www.googleapis.com/auth/spreadsheets', 'https://www.googleapis.com/auth/drive'],
      projectId: 'mylearningproject-429903'
    });

    const client = await auth.getClient();
    const projectId = await auth.getProjectId();
    // Try to get email if available
    const creds = await auth.getCredentials();
    console.log(`Successfully acquired client for project: ${projectId}`);
    console.log(`Authenticated as: ${creds.client_email || 'User Account (Email hidden in ADC)'}`);

    // If it's a user account, we can't easily see the email in the credential object directly without an API call,
    // but usually the permission error implies the active account isn't shared.

    const sheets = google.sheets({ version: 'v4', auth: client });
    // Try to read the spreadsheet
    const SPREADSHEET_ID = '129RDhkQ-OMfADHY9uoShNsPmJ4XJrWn_f4UstRc8eRQ';
    console.log(`Attempting to read sheet: ${SPREADSHEET_ID}`);

    const res = await sheets.spreadsheets.values.get({
      spreadsheetId: SPREADSHEET_ID,
      range: 'Meals!A1:B10',
    });

    console.log('Read success!', res.data.values);
  } catch (error: any) {
    console.error('Auth Test Failed:', error.message);
    if (error.message.includes('insufficient authentication scopes')) {
      console.error('CAUSE: The token is missing required scopes. You must re-run `gcloud auth application-default login` with the --scopes flag AND check the boxes in the browser.');
    }
  }
}

testAuth();
