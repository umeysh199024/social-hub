// One-off check of the Telegram connection. Prints no secrets.
const admin = require("firebase-admin");
admin.initializeApp();
const db = admin.firestore();
let secret = "";
const log = (...a) => console.log(a.map(String).join(" ").split(secret || "\u0000").join("<token>"));

(async () => {
  const posts = await db.collection("posts").orderBy("createdAt", "desc").limit(3).get();
  for (const d of posts.docs) {
    const p = d.data();
    const tg = (p.results || {}).telegram;
    log("post:", JSON.stringify(p.text || "").slice(0, 30), "| status:", p.status, "| telegram:", tg ? (tg.ok ? "OK" : tg.error) : "-");
  }
  const snap = await db.doc("credentials/telegram").get();
  if (!snap.exists) return log("credentials/telegram: NOT SAVED");
  const c = snap.data();
  secret = c.botToken || "";
  log("saved channel:", JSON.stringify(c.chatId));
  log("token saved:", Boolean(secret), "| looks valid:", /^\d{6,}:[\w-]{30,}$/.test(secret), "| length:", secret.length,
      "| has spaces:", /\s/.test(secret));
  if (!secret) return;
  const api = `https://api.telegram.org/bot${secret.trim()}`;
  const get = async (m, q = "") => (await fetch(`${api}/${m}${q}`)).json();
  const me = await get("getMe");
  log("token belongs to:", me.ok ? "@" + me.result.username : "ERROR " + me.description);
  const chat = await get("getChat", `?chat_id=${encodeURIComponent(String(c.chatId).trim())}`);
  log("channel lookup:", chat.ok ? `${chat.result.type} @${chat.result.username} "${chat.result.title}"` : "ERROR " + chat.description);
  if (me.ok && chat.ok) {
    const m = await get("getChatMember", `?chat_id=${chat.result.id}&user_id=${me.result.id}`);
    log("bot in channel:", m.ok ? `${m.result.status}, can_post_messages=${m.result.can_post_messages}` : "ERROR " + m.description);
  }
})().catch((e) => log("FAILED:", e.message));
