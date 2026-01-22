import { Storage } from '@google-cloud/storage';

const BUCKET_NAME = 'health-assistant-uploads-mylearningproject-429903';
const storage = new Storage();

export async function uploadImageToGCS(file: File, path: string): Promise<string> {
  const bucket = storage.bucket(BUCKET_NAME);
  const blob = bucket.file(path);
  const buffer = Buffer.from(await file.arrayBuffer());

  await blob.save(buffer, {
    contentType: file.type,
    resumable: false, // Simple upload for small images
  });

  // Since we made the bucket public readable
  return `https://storage.googleapis.com/${BUCKET_NAME}/${path}`;
}
