// One function per platform. Each takes the post and returns { id, url }.
// Keys are read from Firestore `credentials/{platform}` (written from the app's
// Settings screen; the security rules keep them unreadable from the app).

const admin = require("firebase-admin");
const { buildText, slugify } = require("./text");

const GRAPH = "https://graph.facebook.com/v23.0"; // Meta Graph API version
const THREADS = "https://graph.threads.net/v1.0";
const LINKEDIN_VERSION = process.env.LINKEDIN_VERSION || "202510"; // YYYYMM, see README

const LABELS = {
  website: "Website",
  facebook: "Facebook",
  instagram: "Instagram",
  linkedin: "LinkedIn",
  threads: "Threads",
  pinterest: "Pinterest",
  bluesky: "Bluesky",
  mastodon: "Mastodon",
  tumblr: "Tumblr",
  telegram: "Telegram",
  google: "Google Business",
};

const db = () => admin.firestore();
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

// ---------- helpers ----------

async function creds(ch, keys) {
  const snap = await db().doc(`credentials/${ch}`).get();
  if (!snap.exists) throw new Error(`${LABELS[ch]} isn't connected. Add its keys in Settings.`);
  const c = snap.data();
  const missing = keys.filter((k) => !c[k]);
  if (missing.length) throw new Error(`${LABELS[ch]} is missing: ${missing.join(", ")}. Update it in Settings.`);
  return c;
}

const saveCreds = (ch, patch) => db().doc(`credentials/${ch}`).set(patch, { merge: true });

function errorMessage(body, text) {
  if (!body || typeof body !== "object") return text.slice(0, 300);
  if (body.error && typeof body.error === "object") return body.error.message || JSON.stringify(body.error);
  if (typeof body.error === "string") return body.error_description || body.message || body.error;
  if (body.ok === false && body.description) return body.description; // Telegram
  if (body.meta && body.meta.msg) {
    const detail = Array.isArray(body.errors) && body.errors[0] ? ` (${body.errors[0].detail || body.errors[0].title})` : "";
    return body.meta.msg + detail; // Tumblr
  }
  return body.message || text.slice(0, 300);
}

async function http(label, url, opts = {}) {
  const res = await fetch(url, opts);
  const text = await res.text();
  let body;
  try {
    body = text ? JSON.parse(text) : {};
  } catch {
    body = { raw: text };
  }
  const failed = !res.ok || (body && body.error) || (body && body.ok === false);
  if (failed) throw new Error(`${label} (${res.status}): ${errorMessage(body, text)}`);
  return { body, res };
}

function form(params) {
  const f = new URLSearchParams();
  for (const [k, v] of Object.entries(params)) {
    if (v !== undefined && v !== null && v !== "") f.append(k, String(v));
  }
  return f;
}

const json = (obj, headers = {}) => ({
  method: "POST",
  headers: { "Content-Type": "application/json", ...headers },
  body: JSON.stringify(obj),
});

async function fetchImage(url) {
  const r = await fetch(url);
  if (!r.ok) throw new Error(`Could not download the image (${r.status})`);
  return { buf: Buffer.from(await r.arrayBuffer()), type: r.headers.get("content-type") || "image/jpeg" };
}

function withLink(text, link) {
  return link ? `${text}\n\n${link}` : text;
}

// ---------- Website blog ----------

async function website(post) {
  const site = (await db().doc("hub/site_settings").get()).data() || {};
  const body = ((post.customTexts || {}).website || post.text || "").trim();
  const title = (post.title || body.split("\n")[0] || "Update").trim().slice(0, 120);
  const slug = `${slugify(title)}-${post.id.slice(0, 6).toLowerCase()}`;
  const plain = body.replace(/^#+\s*/gm, "").replace(/\s+/g, " ").trim();
  const description = (post.seoDescription || "").trim() || (plain.length > 155 ? plain.slice(0, 152).trimEnd() + "…" : plain);

  await db().doc(`website_posts/${slug}`).set({
    slug,
    title,
    body,
    description,
    keywords: post.keywords || [],
    imageUrl: post.imageUrl || null,
    link: post.originalLink || null,
    postId: post.id,
    publishedAt: admin.firestore.FieldValue.serverTimestamp(),
  });
  const base = (site.baseUrl || "").replace(/\/+$/, "");
  return { id: slug, url: base ? `${base}/blog/${slug}` : null };
}

// ---------- Facebook Page ----------

async function facebook(post) {
  const c = await creds("facebook", ["pageId", "pageToken"]);
  // Posting needs a *Page* token. If a personal (user) token was pasted, swap it
  // for the Page's own token; with a Page token this simply returns it again.
  let pageToken = c.pageToken;
  try {
    const { body: p } = await http(
      "Facebook",
      `${GRAPH}/${c.pageId}?fields=access_token&access_token=${encodeURIComponent(c.pageToken)}`,
    );
    if (p.access_token && p.access_token !== c.pageToken) {
      pageToken = p.access_token;
      // A Page token made from a long-lived user token never expires: keep it.
      await saveCreds("facebook", { pageToken });
    }
  } catch (e) {
    console.warn("Could not look up the Page token:", e.message);
  }
  c.pageToken = pageToken;
  const message = buildText(post, "facebook");
  if (post.imageUrl) {
    const { body } = await http("Facebook", `${GRAPH}/${c.pageId}/photos`, {
      method: "POST",
      body: form({ url: post.imageUrl, caption: withLink(message, post.link), access_token: c.pageToken }),
    });
    const id = body.post_id || body.id;
    return { id, url: `https://www.facebook.com/${id}` };
  }
  const { body } = await http("Facebook", `${GRAPH}/${c.pageId}/feed`, {
    method: "POST",
    body: form({ message, link: post.link, access_token: c.pageToken }),
  });
  return { id: body.id, url: `https://www.facebook.com/${body.id}` };
}

// ---------- Instagram (business account) ----------

async function instagram(post) {
  if (!post.imageUrl) throw new Error("Instagram needs an image.");
  const c = await creds("instagram", ["igUserId", "accessToken"]);
  const token = c.accessToken;
  const { body: container } = await http("Instagram", `${GRAPH}/${c.igUserId}/media`, {
    method: "POST",
    body: form({ image_url: post.imageUrl, caption: buildText(post, "instagram"), access_token: token }),
  });
  for (let i = 0; i < 15; i++) {
    const { body: s } = await http("Instagram", `${GRAPH}/${container.id}?fields=status_code&access_token=${encodeURIComponent(token)}`);
    if (s.status_code === "FINISHED") break;
    if (s.status_code === "ERROR" || s.status_code === "EXPIRED") {
      throw new Error("Instagram could not process the image. Use a JPG between 4:5 and 1.91:1.");
    }
    await sleep(2000);
  }
  const { body } = await http("Instagram", `${GRAPH}/${c.igUserId}/media_publish`, {
    method: "POST",
    body: form({ creation_id: container.id, access_token: token }),
  });
  let url = null;
  try {
    const { body: m } = await http("Instagram", `${GRAPH}/${body.id}?fields=permalink&access_token=${encodeURIComponent(token)}`);
    url = m.permalink || null;
  } catch {
    /* permalink is nice-to-have */
  }
  return { id: body.id, url };
}

// ---------- LinkedIn company page ----------

// LinkedIn's "little text" format treats these characters as markup.
function linkedinText(s) {
  const escaped = s.replace(/[\\|{}@[\]()<>#*_~]/g, (m) => "\\" + m);
  return escaped.replace(/\\#([\p{L}\p{N}_]+)/gu, "{hashtag|\\#|$1}");
}

async function linkedin(post) {
  const c = await creds("linkedin", ["orgId", "accessToken"]);
  const owner = `urn:li:organization:${c.orgId}`;
  const headers = {
    Authorization: `Bearer ${c.accessToken}`,
    "LinkedIn-Version": LINKEDIN_VERSION,
    "X-Restli-Protocol-Version": "2.0.0",
  };

  let content;
  if (post.imageUrl) {
    const { body: init } = await http(
      "LinkedIn",
      "https://api.linkedin.com/rest/images?action=initializeUpload",
      json({ initializeUploadRequest: { owner } }, headers),
    );
    const { uploadUrl, image } = init.value;
    const img = await fetchImage(post.imageUrl);
    const up = await fetch(uploadUrl, {
      method: "PUT",
      headers: { Authorization: headers.Authorization, "Content-Type": img.type },
      body: img.buf,
    });
    if (!up.ok) throw new Error(`LinkedIn image upload failed (${up.status})`);
    content = { media: { id: image, altText: (post.title || "").slice(0, 300) } };
  }

  const { res } = await http(
    "LinkedIn",
    "https://api.linkedin.com/rest/posts",
    json(
      {
        author: owner,
        commentary: linkedinText(buildText(post, "linkedin")),
        visibility: "PUBLIC",
        distribution: { feedDistribution: "MAIN_FEED", targetEntities: [], thirdPartyDistributionChannels: [] },
        lifecycleState: "PUBLISHED",
        isReshareDisabledByAuthor: false,
        ...(content ? { content } : {}),
      },
      headers,
    ),
  );
  const id = res.headers.get("x-restli-id");
  return { id, url: id ? `https://www.linkedin.com/feed/update/${id}` : null };
}

// ---------- Threads ----------

async function threads(post) {
  const c = await creds("threads", ["userId", "accessToken"]);
  const token = c.accessToken;
  const { body: container } = await http("Threads", `${THREADS}/${c.userId}/threads`, {
    method: "POST",
    body: form({
      media_type: post.imageUrl ? "IMAGE" : "TEXT",
      image_url: post.imageUrl,
      text: buildText(post, "threads"),
      access_token: token,
    }),
  });
  for (let i = 0; i < 15; i++) {
    const { body: s } = await http("Threads", `${THREADS}/${container.id}?fields=status,error_message&access_token=${encodeURIComponent(token)}`);
    if (s.status === "FINISHED") break;
    if (s.status === "ERROR" || s.status === "EXPIRED") throw new Error(`Threads: ${s.error_message || "could not process the post"}`);
    await sleep(2000);
  }
  const { body } = await http("Threads", `${THREADS}/${c.userId}/threads_publish`, {
    method: "POST",
    body: form({ creation_id: container.id, access_token: token }),
  });
  let url = null;
  try {
    const { body: m } = await http("Threads", `${THREADS}/${body.id}?fields=permalink&access_token=${encodeURIComponent(token)}`);
    url = m.permalink || null;
  } catch {
    /* optional */
  }
  return { id: body.id, url };
}

// ---------- Pinterest ----------

async function pinterest(post) {
  if (!post.imageUrl) throw new Error("Pinterest needs an image.");
  const c = await creds("pinterest", ["boardId", "appId", "appSecret", "refreshToken"]);
  const basic = Buffer.from(`${c.appId}:${c.appSecret}`).toString("base64");
  const { body: tok } = await http("Pinterest", "https://api.pinterest.com/v5/oauth/token", {
    method: "POST",
    headers: { Authorization: `Basic ${basic}`, "Content-Type": "application/x-www-form-urlencoded" },
    body: form({ grant_type: "refresh_token", refresh_token: c.refreshToken }),
  });
  if (tok.refresh_token && tok.refresh_token !== c.refreshToken) {
    await saveCreds("pinterest", { refreshToken: tok.refresh_token });
  }
  const { body } = await http(
    "Pinterest",
    "https://api.pinterest.com/v5/pins",
    json(
      {
        board_id: c.boardId,
        title: (post.title || "").slice(0, 100) || undefined,
        description: buildText(post, "pinterest"),
        link: post.link || undefined,
        alt_text: (post.title || "").slice(0, 500) || undefined,
        media_source: { source_type: "image_url", url: post.imageUrl },
      },
      { Authorization: `Bearer ${tok.access_token}` },
    ),
  );
  return { id: body.id, url: `https://www.pinterest.com/pin/${body.id}/` };
}

// ---------- Bluesky ----------

function blueskyFacets(text) {
  const enc = new TextEncoder();
  const byteAt = (i) => enc.encode(text.slice(0, i)).length;
  const facets = [];
  for (const m of text.matchAll(/https?:\/\/[^\s)]+/g)) {
    facets.push({
      index: { byteStart: byteAt(m.index), byteEnd: byteAt(m.index + m[0].length) },
      features: [{ $type: "app.bsky.richtext.facet#link", uri: m[0] }],
    });
  }
  for (const m of text.matchAll(/(^|\s)#([\p{L}\p{N}_]+)/gu)) {
    const start = m.index + m[1].length;
    facets.push({
      index: { byteStart: byteAt(start), byteEnd: byteAt(start + 1 + m[2].length) },
      features: [{ $type: "app.bsky.richtext.facet#tag", tag: m[2] }],
    });
  }
  return facets;
}

async function bluesky(post) {
  const c = await creds("bluesky", ["handle", "appPassword"]);
  const service = "https://bsky.social";
  const { body: session } = await http(
    "Bluesky",
    `${service}/xrpc/com.atproto.server.createSession`,
    json({ identifier: c.handle, password: c.appPassword }),
  );
  const auth = { Authorization: `Bearer ${session.accessJwt}` };
  const text = buildText(post, "bluesky");
  const record = {
    $type: "app.bsky.feed.post",
    text,
    createdAt: new Date().toISOString(),
    langs: ["en"],
    facets: blueskyFacets(text),
  };
  if (post.imageUrl) {
    const img = await fetchImage(post.imageUrl);
    if (img.buf.length <= 950_000) {
      const { body: up } = await http("Bluesky", `${service}/xrpc/com.atproto.repo.uploadBlob`, {
        method: "POST",
        headers: { ...auth, "Content-Type": img.type },
        body: img.buf,
      });
      record.embed = { $type: "app.bsky.embed.images", images: [{ alt: post.title || "", image: up.blob }] };
    }
    // Images over ~1 MB are skipped on Bluesky; the text still goes out.
  }
  const { body } = await http(
    "Bluesky",
    `${service}/xrpc/com.atproto.repo.createRecord`,
    json({ repo: session.did, collection: "app.bsky.feed.post", record }, auth),
  );
  const rkey = body.uri.split("/").pop();
  return { id: body.uri, url: `https://bsky.app/profile/${c.handle}/post/${rkey}` };
}

// ---------- Mastodon ----------

async function mastodon(post) {
  const c = await creds("mastodon", ["instanceUrl", "accessToken"]);
  const base = c.instanceUrl.replace(/\/+$/, "");
  const auth = { Authorization: `Bearer ${c.accessToken}` };
  const mediaIds = [];
  if (post.imageUrl) {
    const img = await fetchImage(post.imageUrl);
    const fd = new FormData();
    fd.append("file", new Blob([img.buf], { type: img.type }), "image");
    if (post.title) fd.append("description", post.title.slice(0, 1400));
    const { body: media } = await http("Mastodon", `${base}/api/v2/media`, { method: "POST", headers: auth, body: fd });
    let ready = Boolean(media.url);
    for (let i = 0; !ready && i < 15; i++) {
      await sleep(2000);
      const { body: m } = await http("Mastodon", `${base}/api/v1/media/${media.id}`, { headers: auth });
      ready = Boolean(m.url);
    }
    mediaIds.push(media.id);
  }
  const { body } = await http(
    "Mastodon",
    `${base}/api/v1/statuses`,
    json(
      { status: buildText(post, "mastodon"), media_ids: mediaIds, visibility: "public", language: "en" },
      { ...auth, "Idempotency-Key": post.id },
    ),
  );
  return { id: body.id, url: body.url };
}

// ---------- Tumblr ----------

async function tumblr(post) {
  const c = await creds("tumblr", ["blogName", "clientId", "clientSecret", "refreshToken"]);
  const { body: tok } = await http("Tumblr", "https://api.tumblr.com/v2/oauth2/token", {
    method: "POST",
    body: form({
      grant_type: "refresh_token",
      client_id: c.clientId,
      client_secret: c.clientSecret,
      refresh_token: c.refreshToken,
    }),
  });
  // Tumblr hands out a new refresh token every time: save it or the next post fails.
  if (tok.refresh_token) await saveCreds("tumblr", { refreshToken: tok.refresh_token });

  const blog = c.blogName.includes(".") ? c.blogName : `${c.blogName}.tumblr.com`;
  const content = [];
  if (post.title) content.push({ type: "text", subtype: "heading1", text: post.title.slice(0, 4096) });
  if (post.imageUrl) content.push({ type: "image", media: [{ url: post.imageUrl }], alt_text: post.title || "" });
  content.push({ type: "text", text: buildText(post, "tumblr") });
  if (post.link) content.push({ type: "link", url: post.link });

  const { body } = await http(
    "Tumblr",
    `https://api.tumblr.com/v2/blog/${blog}/posts`,
    json(
      { content, state: "published", tags: (post.keywords || []).slice(0, 20).join(",") },
      { Authorization: `Bearer ${tok.access_token}` },
    ),
  );
  const id = body.response && (body.response.id_string || body.response.id);
  return { id: String(id), url: `https://${blog}/post/${id}` };
}

// ---------- Telegram channel ----------

async function telegram(post) {
  const c = await creds("telegram", ["botToken", "chatId"]);
  const api = `https://api.telegram.org/bot${c.botToken}`;
  const { body } = post.imageUrl
    ? await http("Telegram", `${api}/sendPhoto`, json({ chat_id: c.chatId, photo: post.imageUrl, caption: buildText(post, "telegram", 1024) }))
    : await http("Telegram", `${api}/sendMessage`, json({ chat_id: c.chatId, text: buildText(post, "telegram") }));
  const id = body.result.message_id;
  const url = String(c.chatId).startsWith("@") ? `https://t.me/${String(c.chatId).slice(1)}/${id}` : null;
  return { id: String(id), url };
}

// ---------- Google Business Profile ----------

async function google(post) {
  const c = await creds("google", ["accountId", "locationId", "clientId", "clientSecret", "refreshToken"]);
  const { body: tok } = await http("Google", "https://oauth2.googleapis.com/token", {
    method: "POST",
    body: form({
      client_id: c.clientId,
      client_secret: c.clientSecret,
      refresh_token: c.refreshToken,
      grant_type: "refresh_token",
    }),
  });
  const payload = {
    languageCode: "en-IN",
    topicType: "STANDARD",
    summary: buildText(post, "google"),
  };
  if (post.link) payload.callToAction = { actionType: "LEARN_MORE", url: post.link };
  if (post.imageUrl) payload.media = [{ mediaFormat: "PHOTO", sourceUrl: post.imageUrl }];
  const { body } = await http(
    "Google Business",
    `https://mybusiness.googleapis.com/v4/accounts/${c.accountId}/locations/${c.locationId}/localPosts`,
    json(payload, { Authorization: `Bearer ${tok.access_token}` }),
  );
  return { id: body.name, url: body.searchUrl || null };
}

// ---------- registry ----------

const PUBLISHERS = { website, facebook, instagram, linkedin, threads, pinterest, bluesky, mastodon, tumblr, telegram, google };

async function publishTo(ch, post) {
  const fn = PUBLISHERS[ch];
  if (!fn) throw new Error(`Unknown platform: ${ch}`);
  return fn(post);
}

/** Runs daily: keeps tokens that expire alive. */
async function refreshLongLivedTokens() {
  // Threads long-lived tokens last 60 days and can be refreshed once they're a day old.
  const snap = await db().doc("credentials/threads").get();
  if (snap.exists && snap.data().accessToken) {
    try {
      const { body } = await http(
        "Threads",
        `https://graph.threads.net/refresh_access_token?grant_type=th_refresh_token&access_token=${encodeURIComponent(snap.data().accessToken)}`,
      );
      if (body.access_token) await saveCreds("threads", { accessToken: body.access_token });
    } catch (e) {
      console.warn("Threads token refresh failed:", e.message);
    }
  }
}

module.exports = { publishTo, refreshLongLivedTokens, LABELS, _test: { linkedinText, blueskyFacets } };
