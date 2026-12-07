// Social Hub backend (Firebase Cloud Functions, region Mumbai).
//
// How a post flows:
//   app saves posts/{id} with status "scheduled"
//   → onPostWritten publishes it right away if it's due
//   → publishDue (every 5 minutes) picks up scheduled posts when their time comes
//   → each platform's result is saved in results.{platform} as it happens
//   → blog() serves the website articles, sitemap and RSS

const { setGlobalOptions } = require("firebase-functions/v2");
const { onDocumentWritten } = require("firebase-functions/v2/firestore");
const { onSchedule } = require("firebase-functions/v2/scheduler");
const { onRequest } = require("firebase-functions/v2/https");
const admin = require("firebase-admin");

admin.initializeApp();
setGlobalOptions({ region: "asia-south1", maxInstances: 5 });

const { publishTo, refreshLongLivedTokens } = require("./publishers");
const { handleBlog } = require("./blog");

const db = admin.firestore();
const { FieldValue, Timestamp } = admin.firestore;

const DUE_GRACE_MS = 30_000;
const STUCK_AFTER_MS = 15 * 60_000;

/** Marks a due post as "publishing" so it's only sent once. Returns its data or null. */
async function claim(ref) {
  return db.runTransaction(async (tx) => {
    const snap = await tx.get(ref);
    if (!snap.exists) return null;
    const p = snap.data();
    if (p.status !== "scheduled") return null;
    if (p.scheduledAt && p.scheduledAt.toMillis() > Date.now() + DUE_GRACE_MS) return null;
    tx.update(ref, { status: "publishing", claimedAt: Timestamp.now() });
    return p;
  });
}

async function publishPost(ref) {
  const p = await claim(ref);
  if (!p) return;

  const channels = p.channels || [];
  const results = { ...(p.results || {}) };
  const post = { ...p, id: ref.id, originalLink: p.link || null };

  // Website first, so every other platform can link to the new article
  // when no link was given. That sends visitors (and Google) to your site.
  const order = [...channels].sort((a, b) => (a === "website" ? -1 : b === "website" ? 1 : 0));
  if (!post.link && results.website && results.website.url) post.link = results.website.url;

  for (const ch of order) {
    if (results[ch] && results[ch].ok) continue; // already sent on an earlier try
    let r;
    try {
      const out = (await publishTo(ch, post)) || {};
      r = { ok: true, id: out.id || null, url: out.url || null, at: new Date().toISOString() };
      if (ch === "website" && !post.link && out.url) post.link = out.url;
    } catch (e) {
      console.error(`[${ref.id}] ${ch} failed:`, e);
      r = { ok: false, error: String((e && e.message) || e).slice(0, 600), at: new Date().toISOString() };
    }
    results[ch] = r;
    await ref.update({ [`results.${ch}`]: r });
  }

  const okCount = channels.filter((c) => results[c] && results[c].ok).length;
  const status = okCount === channels.length ? "published" : okCount === 0 ? "failed" : "partial";
  await ref.update({ status, publishedAt: FieldValue.serverTimestamp() });
}

exports.onPostWritten = onDocumentWritten(
  { document: "posts/{postId}", timeoutSeconds: 300, memory: "512MiB" },
  async (event) => {
    const after = event.data && event.data.after;
    if (!after || !after.exists) return;
    const p = after.data();
    if (p.status !== "scheduled") return;
    if (p.scheduledAt && p.scheduledAt.toMillis() > Date.now() + DUE_GRACE_MS) return; // later: publishDue handles it
    await publishPost(after.ref);
  },
);

exports.publishDue = onSchedule(
  { schedule: "every 5 minutes", timeZone: "Asia/Kolkata", timeoutSeconds: 540, memory: "512MiB" },
  async () => {
    const now = Date.now();

    // Posts stuck in "publishing" (e.g. a crash): put them back; finished platforms are skipped.
    const stuck = await db.collection("posts").where("status", "==", "publishing").get();
    for (const d of stuck.docs) {
      const claimedAt = d.get("claimedAt");
      if (claimedAt && now - claimedAt.toMillis() > STUCK_AFTER_MS) {
        await d.ref.update({ status: "scheduled" });
      }
    }

    // Filtering by time in code avoids needing a composite index.
    const scheduled = await db.collection("posts").where("status", "==", "scheduled").get();
    const due = scheduled.docs
      .filter((d) => !d.get("scheduledAt") || d.get("scheduledAt").toMillis() <= now + DUE_GRACE_MS)
      .slice(0, 20);
    for (const d of due) await publishPost(d.ref);
  },
);

exports.refreshTokens = onSchedule(
  { schedule: "every day 03:17", timeZone: "Asia/Kolkata" },
  () => refreshLongLivedTokens(),
);

// Serves /blog, /blog/<article>, /blog/sitemap.xml, /blog/rss.xml, /blog/feed.json
exports.blog = onRequest({ memory: "256MiB", maxInstances: 10 }, handleBlog);
