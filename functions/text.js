// Turns one post into a version that fits each platform:
// trims to the length limit, adds the right number of hashtags, adds the link
// where the platform makes links clickable.

const LIMITS = {
  website: 50000,
  facebook: 5000,
  instagram: 2200,
  linkedin: 3000,
  threads: 500,
  pinterest: 500,
  bluesky: 300,
  mastodon: 500,
  tumblr: 4000,
  telegram: 4096,
  google: 1500,
};

// How many hashtags suit each platform.
const TAG_COUNT = {
  instagram: 15,
  facebook: 3,
  linkedin: 3,
  threads: 1,
  bluesky: 2,
  mastodon: 4,
  telegram: 3,
};

// Platforms where a link in the text is clickable and we have no separate link field.
const LINK_IN_TEXT = new Set(["linkedin", "threads", "bluesky", "mastodon", "telegram"]);

const segmenter = new Intl.Segmenter("en", { granularity: "grapheme" });
const graphemes = (s) => Array.from(segmenter.segment(s), (x) => x.segment);
const glen = (s) => graphemes(s).length;

function truncate(s, max) {
  const g = graphemes(s);
  if (g.length <= max) return s;
  if (max <= 1) return "…".slice(0, max);
  // Prefer cutting at a word boundary.
  let cut = g.slice(0, max - 1).join("");
  const lastSpace = cut.lastIndexOf(" ");
  if (lastSpace > cut.length * 0.6) cut = cut.slice(0, lastSpace);
  return cut.trimEnd() + "…";
}

function hashtag(keyword) {
  const words = String(keyword)
    .replace(/[^\p{L}\p{N}\s]/gu, " ")
    .trim()
    .split(/\s+/)
    .filter(Boolean);
  if (!words.length) return null;
  return "#" + words.map((w) => w[0].toUpperCase() + w.slice(1)).join("");
}

function hashtags(keywords, n) {
  const seen = new Set();
  const out = [];
  for (const k of keywords || []) {
    const t = hashtag(k);
    if (t && !seen.has(t.toLowerCase())) {
      seen.add(t.toLowerCase());
      out.push(t);
    }
    if (out.length >= n) break;
  }
  return out;
}

/**
 * @param {object} post   the Firestore post (plus `link` possibly filled with the blog URL)
 * @param {string} ch     channel name
 * @param {number} [limitOverride]
 */
function buildText(post, ch, limitOverride) {
  const limit = limitOverride || LIMITS[ch] || 2000;
  const custom = ((post.customTexts || {})[ch] || "").trim();
  const body = custom || (post.text || "").trim();

  const tail = [];
  if (!custom) {
    if (post.link && LINK_IN_TEXT.has(ch)) tail.push(post.link);
    const tags = hashtags(post.keywords, TAG_COUNT[ch] || 0);
    if (tags.length) tail.push(tags.join(" "));
  }
  const suffix = tail.length ? "\n\n" + tail.join("\n") : "";
  const room = limit - glen(suffix);
  if (room < 20) return truncate(body, limit);
  return (truncate(body, room) + suffix).trim();
}

function slugify(s) {
  const slug = String(s || "")
    .normalize("NFKD")
    .replace(/[̀-ͯ]/g, "")
    .toLowerCase()
    .replace(/[^a-z0-9]+/g, "-")
    .replace(/^-+|-+$/g, "")
    .slice(0, 70)
    .replace(/-+$/g, "");
  return slug || "post";
}

module.exports = { LIMITS, buildText, hashtag, hashtags, truncate, glen, slugify };
