// Vercel serverless function — validacija license key-a
// Poziva Lemon Squeezy API i proverava da li je key validan

const LS_API_KEY = process.env.LEMONSQUEEZY_API_KEY;

export default async function handler(req, res) {
  if (req.method !== 'POST') return res.status(405).end();

  const { license_key } = req.body;
  if (!license_key) return res.status(400).json({ valid: false, error: 'no key' });

  try {
    const r = await fetch('https://api.lemonsqueezy.com/v1/licenses/validate', {
      method: 'POST',
      headers: {
        'Accept': 'application/json',
        'Content-Type': 'application/json',
        'Authorization': `Bearer ${LS_API_KEY}`,
      },
      body: JSON.stringify({ license_key }),
    });

    const data = await r.json();
    const valid = data?.activated === true || data?.meta?.status === 'active';

    res.status(200).json({ valid, status: data?.meta?.status ?? 'unknown' });
  } catch (e) {
    res.status(500).json({ valid: false, error: e.message });
  }
}
