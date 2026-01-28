import { Storage } from '@google-cloud/storage';

const BUCKET_NAME = 'health-assistant-uploads-mylearningproject-429903';
const storage = new Storage();

export async function uploadImageToGCS(file: File, path: string): Promise<string> {
  const bucket = storage.bucket(BUCKET_NAME);
  const blob = bucket.file(path);
  const buffer = Buffer.from(await file.arrayBuffer());

  await blob.save(buffer, {
    contentType: file.type,
    resumable: false, 
  });

  // Return the Canonical URL (storage.googleapis.com) 
  // This is NOT public anymore, but serves as the identifier.
  return `https://storage.googleapis.com/${BUCKET_NAME}/${path}`;
}

export async function getSignedUrl(pathOrUrl: string): Promise<string> {
  // Extract path if it's a full URL
  let path = pathOrUrl;
  const prefix = `https://storage.googleapis.com/${BUCKET_NAME}/`;
  if (path.startsWith(prefix)) {
    path = path.replace(prefix, '');
  }

  const bucket = storage.bucket(BUCKET_NAME);
  const file = bucket.file(path);

  // Generate Signed URL valid for 1 hour
  const [url] = await file.getSignedUrl({
    version: 'v4',
    action: 'read',
    expires: Date.now() + 60 * 60 * 1000, // 1 hour
  });

  return url;
}
