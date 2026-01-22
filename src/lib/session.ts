import { auth as nextAuth } from '@/auth';

export async function auth() {
  if (process.env.MOCK_AUTH === 'true') {
    return {
      user: {
        name: 'Local Dev User',
        email: 'dev@localhost',
        image: 'https://via.placeholder.com/150' 
      },
      expires: '2099-12-31T23:59:59.999Z',
    };
  }
  return await nextAuth();
}
