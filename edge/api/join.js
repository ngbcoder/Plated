// Landing page for Castiron household invite links:
//   GET https://castironapp.vercel.app/join?code=XXXXXX
// Phones with the app installed and the App Link verified
// (see /.well-known/assetlinks.json) open the app directly and never see
// this page; everyone else lands here to copy the code or open the app
// via the castiron://join deep link.
module.exports = function handler(req, res) {
  res.setHeader('Content-Type', 'text/html; charset=utf-8');
  if (req.method !== 'GET' && req.method !== 'HEAD') {
    res.setHeader('Allow', ['GET', 'HEAD']);
    return res.status(405).json({ error: `Method ${req.method} Not Allowed` });
  }

  const rawCode = (req.query && req.query.code) || '';
  const code = /^[A-Za-z0-9]{4,12}$/.test(rawCode) ? rawCode.toUpperCase() : null;

  const intentUri = code
    ? `intent://join?code=${code}#Intent;scheme=castiron;package=com.hoid.castiron;action=android.intent.action.VIEW;end`
    : 'castiron://join';

  const codeBlock = code
    ? `
      <div class="code-row">
        <span class="code" id="invite-code">${code}</span>
        <button type="button" id="copy-btn">Copy code</button>
      </div>
      <p class="hint">In Castiron, open your household screen and use this code to join the family kitchen.</p>`
    : `
      <p class="hint">This invite link is missing its code. Ask the person who invited you to copy the link again from Castiron.</p>`;

  return res.status(200).send(`<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="UTF-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1.0" />
  <title>Join a Castiron Household</title>
  <style>
    * { box-sizing: border-box; margin: 0; padding: 0; }
    body { background: #121212; color: #f3f4f6; font-family: -apple-system, "Segoe UI", Roboto, sans-serif; display: flex; align-items: center; justify-content: center; min-height: 100vh; padding: 24px; }
    .card { background: #1e1e1e; border: 1px solid #2a2a2a; border-radius: 24px; padding: 32px; width: 100%; max-width: 480px; text-align: center; }
    .badge { display: inline-flex; align-items: center; justify-content: center; width: 64px; height: 64px; border-radius: 20px; background: linear-gradient(135deg, #e05a47, #e89d25); color: #fff; font-size: 32px; font-weight: 700; margin-bottom: 20px; }
    h1 { font-size: 26px; margin-bottom: 12px; }
    .sub { color: #b8bec9; line-height: 1.5; margin-bottom: 24px; }
    .code-row { display: flex; gap: 12px; align-items: stretch; justify-content: center; margin-bottom: 16px; }
    .code { flex: 1; max-width: 260px; display: flex; align-items: center; justify-content: center; padding: 14px 20px; border: 1px dashed #4a4f5a; border-radius: 16px; font-size: 24px; font-weight: 700; letter-spacing: 4px; }
    button { border: 0; border-radius: 999px; padding: 14px 22px; font-size: 15px; font-weight: 600; cursor: pointer; background: #2a2e37; color: #f3f4f6; }
    .open-btn { display: block; width: 100%; padding: 15px 22px; border-radius: 999px; background: #e05a47; color: #fff; font-size: 16px; font-weight: 700; text-decoration: none; margin-top: 8px; }
    .hint { color: #9aa1af; font-size: 14px; line-height: 1.5; margin-bottom: 24px; }
    .steps { text-align: left; color: #b8bec9; font-size: 14px; line-height: 1.6; margin: 0 auto 8px; max-width: 340px; padding-left: 20px; }
  </style>
</head>
<body>
  <main class="card">
    <div class="badge">C</div>
    <h1>You're invited to a Castiron kitchen</h1>
    <p class="sub">Share recipes, meal plans, and grocery lists with your household in real time.</p>
    ${codeBlock}
    <a class="open-btn" href="${intentUri}">Open Castiron</a>
    <ol class="steps" style="margin-top: 24px;">
      <li>Install Castiron if you don't have it yet.</li>
      <li>Open Castiron and sign in (or create an account).</li>
      <li>Use the invite code above to join the household.</li>
    </ol>
  </main>
  <script>
    var btn = document.getElementById('copy-btn');
    if (btn) {
      btn.addEventListener('click', function () {
        var code = document.getElementById('invite-code').textContent;
        navigator.clipboard.writeText(code).then(function () {
          btn.textContent = 'Copied!';
          setTimeout(function () { btn.textContent = 'Copy code'; }, 2000);
        });
      });
    }
  </script>
</body>
</html>`);
};
