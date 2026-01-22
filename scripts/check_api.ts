
async function checkApi() {
  try {
    const res = await fetch('http://localhost:3000/api/data', { cache: 'no-store' });
    const json = await res.json();
    console.log('API Status:', res.status);
    console.log('Meals Count:', json.meals?.length);
    if (json.meals?.length > 0) {
      console.log('First Meal:', JSON.stringify(json.meals[0], null, 2));
    } else {
      console.log('Meals array is empty!');
    }
  } catch (err) {
    console.error('Fetch failed:', err);
  }
}
checkApi();
