// Server-rendered blog pages, built for Google:
// real HTML (not JavaScript-loaded), proper titles and descriptions,
// canonical URLs, Open Graph tags, structured data (schema.org), a sitemap and RSS.

const admin = require("firebase-admin");

const db = () => admin.firestore();
const PAGE_SIZE = 20;

const esc = (s) =>
  String(s == null ? "" : s)
    .replace(/&/g, "&amp;")
    .replace(/</g, "&lt;")
    .replace(/>/g, "&gt;")
    .replace(/"/g, "&quot;")
    .replace(/'/g, "&#39;");

const jsonLd = (obj) => `<script type="application/ld+json">${JSON.stringify(obj).replace(/</g, "\\u003c")}</script>`;

/** Plain text with light formatting: blank line = paragraph, "## " = heading, "- " = list, URLs become links. */
function renderBody(text) {
  const linkify = (s) =>
    esc(s).replace(/https?:\/\/[^\s<]+/g, (u) => `<a href="${u}" rel="noopener">${u}</a>`);
  const blocks = String(text || "").trim().split(/\n\s*\n/);
  return blocks
    .map((b) => {
      const lines = b.split("\n");
      if (/^#{1,3}\s/.test(b)) {
        const level = Math.max(2, Math.min(b.match(/^#+/)[0].length, 4)); // the page title is the only h1
        const [head, ...rest] = lines;
        const h = `<h${level}>${esc(head.replace(/^#+\s*/, ""))}</h${level}>`;
        return rest.length ? h + `<p>${rest.map(linkify).join("<br>")}</p>` : h;
      }
      if (lines.every((l) => /^\s*[-•*]\s+/.test(l))) {
        return `<ul>${lines.map((l) => `<li>${linkify(l.replace(/^\s*[-•*]\s+/, ""))}</li>`).join("")}</ul>`;
      }
      return `<p>${lines.map(linkify).join("<br>")}</p>`;
    })
    .join("\n");
}

const fmtDate = (d) =>
  d ? d.toLocaleDateString("en-IN", { day: "numeric", month: "long", year: "numeric", timeZone: "Asia/Kolkata" }) : "";

function organization(site, base) {
  const org = {
    "@type": "Organization",
    name: site.siteName || "Our studio",
    url: base || undefined,
    logo: site.logoUrl || undefined,
    email: site.email || undefined,
    telephone: site.phone || undefined,
  };
  if (site.city || site.region) {
    org.address = {
      "@type": "PostalAddress",
      addressLocality: site.city || undefined,
      addressRegion: site.region || undefined,
      addressCountry: "IN",
    };
  }
  return org;
}

function layout({ site, base, title, description, canonical, image, head = "", body, type = "website" }) {
  const siteName = site.siteName || "Blog";
  return `<!doctype html>
<html lang="en-IN">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>${esc(title)}</title>
<meta name="description" content="${esc(description)}">
${canonical ? `<link rel="canonical" href="${esc(canonical)}">` : ""}
<meta name="robots" content="index, follow, max-image-preview:large">
<meta property="og:site_name" content="${esc(siteName)}">
<meta property="og:type" content="${type}">
<meta property="og:title" content="${esc(title)}">
<meta property="og:description" content="${esc(description)}">
<meta property="og:locale" content="en_IN">
${canonical ? `<meta property="og:url" content="${esc(canonical)}">` : ""}
${image ? `<meta property="og:image" content="${esc(image)}">` : ""}
<meta name="twitter:card" content="${image ? "summary_large_image" : "summary"}">
${base ? `<link rel="alternate" type="application/rss+xml" title="${esc(siteName)}" href="${esc(base)}/blog/rss.xml">` : ""}
${head}
<style>
:root{--bg:#fff;--fg:#16151c;--muted:#5d5b68;--line:#e6e4ee;--accent:#5b3df5}
@media (prefers-color-scheme:dark){:root{--bg:#111016;--fg:#ecebf2;--muted:#a3a1b0;--line:#2a2833;--accent:#9d8bff}}
*{box-sizing:border-box}body{margin:0;background:var(--bg);color:var(--fg);font:17px/1.7 system-ui,-apple-system,"Segoe UI",Roboto,sans-serif}
a{color:var(--accent)}header,main,footer{max-width:760px;margin:0 auto;padding:0 20px}
header{display:flex;justify-content:space-between;align-items:center;padding-top:20px;padding-bottom:20px;border-bottom:1px solid var(--line)}
header a{color:var(--fg);text-decoration:none;font-weight:700}nav a{font-weight:500;margin-left:16px;color:var(--muted)}
h1{font-size:clamp(28px,5vw,40px);line-height:1.2;margin:32px 0 8px}h2,h3,h4{line-height:1.3;margin-top:1.6em}
.meta{color:var(--muted);font-size:14px}.hero{width:100%;height:auto;border-radius:14px;margin:20px 0}
.card{display:block;padding:20px 0;border-bottom:1px solid var(--line);text-decoration:none;color:inherit}
.card h2{margin:0 0 6px;font-size:22px;color:var(--fg)}.card p{margin:0;color:var(--muted)}
.tags{margin:28px 0;display:flex;flex-wrap:wrap;gap:8px}.tags span{font-size:13px;padding:4px 10px;border:1px solid var(--line);border-radius:20px;color:var(--muted)}
.pager{display:flex;justify-content:space-between;margin:28px 0}footer{color:var(--muted);font-size:14px;padding-top:40px;padding-bottom:40px}
</style>
</head>
<body>
<header><a href="${esc(base || "/")}">${esc(siteName)}</a><nav><a href="${esc(base)}/blog">Blog</a></nav></header>
<main>
${body}
</main>
<footer>© ${new Date().getFullYear()} ${esc(siteName)}${site.city ? ` · ${esc(site.city)}, India` : ""}${site.email ? ` · <a href="mailto:${esc(site.email)}">${esc(site.email)}</a>` : ""}</footer>
</body>
</html>`;
}

async function loadSite() {
  const site = (await db().doc("hub/site_settings").get()).data() || {};
  return { site, base: (site.baseUrl || "").replace(/\/+$/, "") };
}

async function indexPage(req, res, page) {
  const { site, base } = await loadSite();
  const snap = await db()
    .collection("website_posts")
    .orderBy("publishedAt", "desc")
    .offset((page - 1) * PAGE_SIZE)
    .limit(PAGE_SIZE + 1)
    .get();
  const docs = snap.docs.slice(0, PAGE_SIZE);
  const hasMore = snap.docs.length > PAGE_SIZE;
  const siteName = site.siteName || "Blog";
  const title = page > 1 ? `Blog: page ${page} | ${siteName}` : `${site.tagline || "Blog"} | ${siteName}`;
  const description = site.tagline
    ? `${site.tagline}. News, work and ideas from ${siteName}.`
    : `News, work and ideas from ${siteName}.`;

  const cards = docs
    .map((d) => {
      const p = d.data();
      const date = p.publishedAt ? p.publishedAt.toDate() : null;
      return `<a class="card" href="${esc(base)}/blog/${esc(p.slug)}"><h2>${esc(p.title)}</h2><p class="meta">${fmtDate(date)}</p><p>${esc(p.description)}</p></a>`;
    })
    .join("\n");

  const body = `<h1>${esc(page > 1 ? `Blog, page ${page}` : site.tagline || "Blog")}</h1>
${cards || "<p>No articles yet.</p>"}
<div class="pager">${page > 1 ? `<a href="${esc(base)}/blog${page > 2 ? `?page=${page - 1}` : ""}">← Newer</a>` : "<span></span>"}${hasMore ? `<a href="${esc(base)}/blog?page=${page + 1}">Older →</a>` : ""}</div>`;

  const ld = jsonLd({ "@context": "https://schema.org", "@type": "Blog", name: `${siteName} Blog`, url: `${base}/blog`, publisher: organization(site, base) });
  res.set("Cache-Control", "public, max-age=300, s-maxage=600");
  res.send(layout({ site, base, title, description, canonical: `${base}/blog${page > 1 ? `?page=${page}` : ""}`, head: ld, body }));
}

async function articlePage(req, res, slug) {
  const { site, base } = await loadSite();
  const snap = await db().doc(`website_posts/${slug}`).get();
  if (!snap.exists) {
    res.status(404).send(layout({ site, base, title: "Not found", description: "This article doesn't exist.", body: `<h1>Not found</h1><p><a href="${esc(base)}/blog">See all articles</a></p>` }));
    return;
  }
  const p = snap.data();
  const date = p.publishedAt ? p.publishedAt.toDate() : new Date();
  const url = `${base}/blog/${p.slug}`;
  const siteName = site.siteName || "";
  const title = siteName && (p.title.length + siteName.length) < 68 ? `${p.title} | ${siteName}` : p.title;

  const ld = jsonLd({
    "@context": "https://schema.org",
    "@type": "BlogPosting",
    headline: p.title.slice(0, 110),
    description: p.description,
    image: p.imageUrl ? [p.imageUrl] : undefined,
    datePublished: date.toISOString(),
    dateModified: date.toISOString(),
    inLanguage: "en-IN",
    keywords: (p.keywords || []).join(", ") || undefined,
    mainEntityOfPage: { "@type": "WebPage", "@id": url },
    author: organization(site, base),
    publisher: organization(site, base),
  });

  const body = `<article>
<h1>${esc(p.title)}</h1>
<p class="meta"><time datetime="${date.toISOString()}">${fmtDate(date)}</time>${siteName ? ` · ${esc(siteName)}` : ""}</p>
${p.imageUrl ? `<img class="hero" src="${esc(p.imageUrl)}" alt="${esc(p.title)}" loading="eager">` : ""}
${renderBody(p.body)}
${p.link ? `<p><a href="${esc(p.link)}" rel="noopener">${esc(p.link)}</a></p>` : ""}
${(p.keywords || []).length ? `<div class="tags">${p.keywords.map((k) => `<span>${esc(k)}</span>`).join("")}</div>` : ""}
</article>
<p><a href="${esc(base)}/blog">← All articles</a></p>`;

  res.set("Cache-Control", "public, max-age=300, s-maxage=3600");
  res.send(layout({ site, base, title, description: p.description, canonical: url, image: p.imageUrl, head: ld, body, type: "article" }));
}

async function sitemap(req, res) {
  const { base } = await loadSite();
  const snap = await db().collection("website_posts").orderBy("publishedAt", "desc").limit(5000).get();
  const urls = [`<url><loc>${esc(base)}/blog</loc><changefreq>daily</changefreq></url>`].concat(
    snap.docs.map((d) => {
      const p = d.data();
      const lastmod = p.publishedAt ? p.publishedAt.toDate().toISOString() : "";
      return `<url><loc>${esc(base)}/blog/${esc(p.slug)}</loc>${lastmod ? `<lastmod>${lastmod}</lastmod>` : ""}</url>`;
    }),
  );
  res.set("Content-Type", "application/xml; charset=utf-8");
  res.set("Cache-Control", "public, max-age=600");
  res.send(`<?xml version="1.0" encoding="UTF-8"?>\n<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">\n${urls.join("\n")}\n</urlset>`);
}

async function rss(req, res) {
  const { site, base } = await loadSite();
  const snap = await db().collection("website_posts").orderBy("publishedAt", "desc").limit(30).get();
  const items = snap.docs
    .map((d) => {
      const p = d.data();
      const date = p.publishedAt ? p.publishedAt.toDate().toUTCString() : "";
      return `<item><title>${esc(p.title)}</title><link>${esc(base)}/blog/${esc(p.slug)}</link><guid>${esc(base)}/blog/${esc(p.slug)}</guid><pubDate>${date}</pubDate><description>${esc(p.description)}</description></item>`;
    })
    .join("\n");
  res.set("Content-Type", "application/rss+xml; charset=utf-8");
  res.set("Cache-Control", "public, max-age=600");
  res.send(`<?xml version="1.0" encoding="UTF-8"?>\n<rss version="2.0"><channel><title>${esc(site.siteName || "Blog")}</title><link>${esc(base)}/blog</link><description>${esc(site.tagline || "")}</description><language>en-in</language>\n${items}\n</channel></rss>`);
}

async function feedJson(req, res) {
  const { base } = await loadSite();
  const limit = Math.min(Math.max(parseInt(req.query.limit, 10) || 6, 1), 30);
  const snap = await db().collection("website_posts").orderBy("publishedAt", "desc").limit(limit).get();
  res.set("Access-Control-Allow-Origin", "*");
  res.set("Cache-Control", "public, max-age=300");
  res.json(
    snap.docs.map((d) => {
      const p = d.data();
      return {
        title: p.title,
        description: p.description,
        imageUrl: p.imageUrl || null,
        url: `${base}/blog/${p.slug}`,
        publishedAt: p.publishedAt ? p.publishedAt.toDate().toISOString() : null,
      };
    }),
  );
}

async function handleBlog(req, res) {
  try {
    // Works both behind Firebase Hosting (/blog/...) and on the raw function URL.
    let path = req.path.replace(/\/+$/, "");
    path = path.replace(/^\/blog/, "") || "/";
    if (path === "/") return await indexPage(req, res, Math.max(parseInt(req.query.page, 10) || 1, 1));
    if (path === "/sitemap.xml") return await sitemap(req, res);
    if (path === "/rss.xml") return await rss(req, res);
    if (path === "/feed.json") return await feedJson(req, res);
    const slug = path.slice(1);
    if (/^[a-z0-9-]+$/.test(slug)) return await articlePage(req, res, slug);
    res.status(404).send("Not found");
  } catch (e) {
    console.error(e);
    res.status(500).send("Something went wrong.");
  }
}

module.exports = { handleBlog, _test: { renderBody, layout } };
