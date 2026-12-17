module.exports = function handler(req, res) {
  res.setHeader('Content-Type', 'text/html; charset=utf-8');
  res.status(200).send(`<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="UTF-8">
  <meta name="viewport" content="width=device-width, initial-scale=1.0">
  <title>Castiron — Sync Status & Edge API</title>
  <link rel="preconnect" href="https://fonts.googleapis.com">
  <link rel="preconnect" href="https://fonts.gstatic.com" crossorigin>
  <link href="https://fonts.googleapis.com/css2?family=Plus+Jakarta+Sans:wght@400;500;600;700&display=swap" rel="stylesheet">
  <style>
    :root {
      --bg: #121212;
      --surface: #1e1e1e;
      --surface-border: #2a2a2a;
      --primary: #e05a47;
      --primary-hover: #f87171;
      --success: #4a7c59;
      --text: #f3f4f6;
      --text-muted: #9ca3af;
    }
    * { box-sizing: border-box; margin: 0; padding: 0; font-family: 'Plus Jakarta Sans', sans-serif; }
    body { background-color: var(--bg); color: var(--text); display: flex; flex-direction: column; align-items: center; justify-content: center; min-height: 100vh; padding: 20px; }
    .card { background-color: var(--surface); border: 1px solid var(--surface-border); border-radius: 24px; padding: 32px; width: 100%; max-width: 480px; box-shadow: 0 10px 25px rgba(0,0,0,0.3); }
    .header { display: flex; align-items: center; gap: 16px; margin-bottom: 24px; }
    .logo { width: 48px; height: 48px; background: linear-gradient(135deg, var(--primary), #e89d25); border-radius: 14px; display: flex; align-items: center; justify-content: center; font-weight: 700; font-size: 24px; color: white; }
    h1 { font-size: 24px; font-weight: 700; letter-spacing: -0.5px; }
    .subtitle { color: var(--text-muted); font-size: 14px; margin-top: 2px; }
    .status-box { background-color: rgba(74, 124, 89, 0.15); border: 1px solid rgba(74, 124, 89, 0.3); border-radius: 16px; padding: 16px; display: flex; align-items: center; gap: 12px; margin-bottom: 24px; }
    .status-dot { width: 12px; height: 12px; background-color: var(--success); border-radius: 50%; box-shadow: 0 0 8px var(--success); }
    .status-text h3 { font-size: 15px; font-weight: 600; }
    .status-text p { font-size: 13px; color: var(--text-muted); }
    .endpoint-info { background-color: #161616; border: 1px solid var(--surface-border); border-radius: 12px; padding: 14px; font-family: monospace; font-size: 13px; color: var(--primary-hover); margin-bottom: 24px; word-break: break-all; }
    .footer { text-align: center; font-size: 13px; color: var(--text-muted); }
    .footer a { color: var(--primary); text-decoration: none; }
  </style>
</head>
<body>
  <div class="card">
    <div class="header">
      <div class="logo">C</div>
      <div>
        <h1>Castiron Edge Sync</h1>
        <div class="subtitle">Serverless Family Recipe Backend</div>
      </div>
    </div>
    <div class="status-box">
      <div class="status-dot"></div>
      <div class="status-text">
        <h3>All Systems Operational</h3>
        <p>Neon Postgres & Upstash connected</p>
      </div>
    </div>
    <div class="endpoint-info">POST /api/sync</div>
    <div class="footer">Powered by Vercel & Neon Postgres</div>
  </div>
</body>
</html>`);
};
