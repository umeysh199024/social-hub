/*
  Shows your latest blog articles on any page of your HTML website.

  1. Copy this file next to your website's HTML files.
  2. Where you want the articles to appear, paste:

       <div id="latest-posts" data-limit="3"></div>
       <script src="latest-posts.js" defer></script>

  If your blog runs on the same domain (recommended, see README), nothing else is
  needed. Otherwise set data-feed to the full address, for example
  data-feed="https://blog.yourdomain.com/blog/feed.json".
*/
(function () {
  var el = document.getElementById("latest-posts");
  if (!el) return;
  var feed = el.getAttribute("data-feed") || "/blog/feed.json";
  var limit = el.getAttribute("data-limit") || "3";

  var style = document.createElement("style");
  style.textContent =
    "#latest-posts{display:grid;gap:20px;grid-template-columns:repeat(auto-fill,minmax(240px,1fr))}" +
    "#latest-posts a{display:block;text-decoration:none;color:inherit;border:1px solid rgba(127,127,127,.25);border-radius:14px;overflow:hidden}" +
    "#latest-posts img{width:100%;aspect-ratio:16/9;object-fit:cover;display:block}" +
    "#latest-posts .lp-body{padding:14px 16px}#latest-posts h3{margin:0 0 6px;font-size:18px;line-height:1.3}" +
    "#latest-posts p{margin:0;opacity:.75;font-size:14px;line-height:1.5}";
  document.head.appendChild(style);

  function esc(s) {
    var d = document.createElement("div");
    d.textContent = s == null ? "" : String(s);
    return d.innerHTML;
  }

  fetch(feed + (feed.indexOf("?") < 0 ? "?" : "&") + "limit=" + encodeURIComponent(limit))
    .then(function (r) { return r.json(); })
    .then(function (posts) {
      el.innerHTML = posts
        .map(function (p) {
          return (
            '<a href="' + esc(p.url) + '">' +
            (p.imageUrl ? '<img src="' + esc(p.imageUrl) + '" alt="" loading="lazy">' : "") +
            '<div class="lp-body"><h3>' + esc(p.title) + "</h3><p>" + esc(p.description) + "</p></div></a>"
          );
        })
        .join("");
    })
    .catch(function () { el.style.display = "none"; });
})();
