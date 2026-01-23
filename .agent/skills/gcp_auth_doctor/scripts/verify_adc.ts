
import { GoogleAuth } from 'google-auth-library';
import fs from 'fs';
import path from 'path';
import os from 'os';

async function verifyADC() {
  console.log('🔍 GCP Auth Doctor: Starting Diagnosis...');
  
  // 1. Check for ADC File
  const adcPath = process.env.GOOGLE_APPLICATION_CREDENTIALS || 
    path.join(os.homedir(), '.config/gcloud/application_default_credentials.json');
  
  const hasAdc = fs.existsSync(adcPath);
  console.log(`\n📂 Credential File: ${hasAdc ? '✅ Found' : '❌ MISSING'}`);
  if (hasAdc) console.log(`   Path: ${adcPath}`);
  
  if (!hasAdc) {
    console.error('   FATAL: No ADC credentials found. Run the "fix" command.');
    process.exit(1);
  }

  // 2. Inspect Credential Content (Safe Logic)
  try {
    const credContent = JSON.parse(fs.readFileSync(adcPath, 'utf8'));
    console.log(`   Type: ${credContent.type || 'Unknown'}`);
    console.log(`   Client ID: ${credContent.client_id ? '...'+credContent.client_id.slice(-10) : 'N/A'}`);
    console.log(`   Quota Project: ${credContent.quota_project_id || 'N/A'}`);
  } catch (e) {
    console.error('   ⚠️ Error reading ADC file JSON.');
  }

  // 3. Test Actual Auth & Scopes
  console.log('\n🔑 Verifying Usage & Scopes...');
  try {
    const auth = new GoogleAuth({
      scopes: ['https://www.googleapis.com/auth/cloud-platform']
    });
    
    // Attempt to get client and credentials
    const client = await auth.getClient();
    const projectId = await auth.getProjectId();
    const creds = await auth.getCredentials();

    console.log(`   Project ID: ${projectId} (✅ Resolved)`);
    console.log(`   Principal: ${creds.client_email || 'Unknown User (Oauth)'}`);
    
    // Scope Check (If available in credential object)
    // Note: User credentials often don't explicitly list scopes in the object, 
    // but we can infer permissions by checking 'refresh_token' presence.
    if (creds.refresh_token) {
      console.log('   Refresh Token: ✅ Present (Long-lived access)');
    } else {
      console.log('   Refresh Token: ⚠️ Missing (Might expire)');
    }

    console.log('\n✅ Diagnosis: ADC is Configured correctly for SDK usage.');
    
  } catch (e: any) {
    console.error('\n❌ AUTH FAILURE:');
    console.error(`   ${e.message}`);
    console.log('\n💡 Suggestion: Run the "Fix Auth" command provided in the skill.');
    process.exit(1);
  }
}

verifyADC().catch(console.error);
