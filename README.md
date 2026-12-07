# Social Hub: one post, everywhere

Write a post once on your Android phone and it goes out to your **website blog,
Facebook, Instagram, LinkedIn, Threads, Pinterest, Bluesky, Mastodon, Tumblr,
Telegram and Google Business Profile**, either straight away or at a time you pick.

Every post also becomes a **search-friendly article on your own website**. Each one
gets its own page with a proper title, description, keywords, structured data and
a sitemap entry, so over time Google has more and more pages from you about
*AI filmmaking* and *virtual film production*. When you don't add a link, every
social post links back to that article, which sends visitors to your site.

```
 Android app ──saves post──▶ Firebase (Mumbai) ──publishes──▶ Website blog
   (Flutter)                  database + backend               Facebook · Instagram · LinkedIn
                                                               Threads · Pinterest · Bluesky
                                                               Mastodon · Tumblr · Telegram
                                                               Google Business Profile
```

You don't need every platform on day one. Connect the ones you use, and the rest
stay greyed out in the app until you add their keys.

---

## What it costs

| Item | Cost |
|---|---|
| Meta, LinkedIn, Pinterest, Threads, Bluesky, Mastodon, Tumblr, Telegram, Google developer accounts and APIs | **Free** |
| Firebase (database, backend, hosting) | Needs the pay-as-you-go **Blaze** plan. At a few dozen posts a day this usually stays inside the free allowance or costs a few rupees a month. Set a budget alert (step 1). |
| X (Twitter) | Its API is paid, so it isn't included. |
| Ads (phase 2) | Only what you spend on the ads themselves. |

---

## Setup (about 1–2 hours, plus waiting for approvals)

You need a computer for setup; after that everything happens on your phone.

### 1. Create the Firebase project
1. Go to <https://console.firebase.google.com> → **Add project** (e.g. `vfp-social-hub`).
2. Upgrade to **Blaze** (bottom-left ⚙ → Usage and billing). In Google Cloud billing, add a **budget alert** of ₹500.
3. **Build → Firestore Database → Create database**. Location: **asia-south1 (Mumbai)**.
4. **Build → Storage → Get started**, using the same location.
5. **Build → Authentication → Get started → Email/Password → Enable**. Then **Users → Add user** with your email and a password. This is your app login.

### 2. Install the tools on your computer
- Flutter: <https://docs.flutter.dev/get-started/install> (choose Android). Run `flutter doctor` until Android shows a tick.
- Node.js 22: <https://nodejs.org>
- Firebase tools: `npm install -g firebase-tools`, then `firebase login`
- FlutterFire: `dart pub global activate flutterfire_cli`

### 3. Put your email in the security rules
Open `firestore.rules` and `storage.rules` and replace `you@yourcompany.com` with
the login email(s) from step 1.5. Only these people can use the app.

### 4. Deploy the backend and website
In this folder:
```bash
firebase use --add            # pick the project you created
cd functions && npm install && cd ..
```
**Website:** copy your existing HTML website files into `website/public/`.
Your site is then hosted by Firebase, and `/blog` on the same domain is your
new auto-updating blog. Same domain is best for Google.
```bash
firebase deploy
```
Then in Firebase **Hosting → Add custom domain**, connect your domain. Firebase
gives you the DNS records to add at your domain registrar, and SSL is free.

> Prefer to keep your site where it is? Skip copying files and connect a
> sub-domain like `blog.yourdomain.com` to Firebase Hosting instead. Articles then
> live at `blog.yourdomain.com/blog/...`.

**Show the latest articles on your homepage:** copy `website/latest-posts.js`
into your site and paste where you want them:
```html
<div id="latest-posts" data-limit="3"></div>
<script src="latest-posts.js" defer></script>
```

### 5. Build the Android app
```bash
flutter create . --platforms=android --org com.yourcompany
flutterfire configure          # pick your project, tick Android only
```
Two small edits in the `android/` folder that was just created:
- `android/app/build.gradle` (or `build.gradle.kts`): set `minSdk = 23`.
- `android/app/src/main/AndroidManifest.xml`: add this line above `<application`:
  `<uses-permission android:name="android.permission.INTERNET"/>`

Install it on your phone (USB debugging on, phone plugged in):
```bash
flutter run --release
```
Or build an installable file: `flutter build apk --release`. The APK is in
`build/app/outputs/flutter-apk/app-release.apk`; send it to your phone and open it.

### 6. In the app: Settings → Website & SEO details
Fill in your company name (**Virtual Film Production**), your website address
(`https://yourdomain.com`), a one-line description such as *AI filmmaking studio in
India*, and your city and state. These appear on every blog page and in Google's
structured data.

### 7. In the app: connect each platform
Settings → tap a platform → paste its keys. Here's where to get them:

<details><summary><b>Facebook + Instagram</b> (one setup covers both)</summary>

1. Instagram must be a **Business or Creator** account, linked to your Facebook Page (Instagram app → Settings → Account type; then link the Page).
2. <https://developers.facebook.com> → **My Apps → Create app** → type **Business**.
3. Add the products **Facebook Login for Business** and **Instagram**.
4. Open **Tools → Graph API Explorer**, select your app, and add the permissions:
   `pages_show_list, pages_read_engagement, pages_manage_posts, instagram_basic, instagram_content_publish, business_management`. Click **Generate Access Token**.
5. Make it long-lived: **Tools → Access Token Debugger** → paste → **Extend Access Token**.
6. In Graph API Explorer with that token, call `me/accounts`. Copy your Page's **id** (→ *Page ID*) and **access_token** (→ *Page access token*). A Page token made from a long-lived token doesn't expire.
7. Call `<PAGE_ID>?fields=instagram_business_account`. The id inside is your **Instagram business account ID**.
8. In the app, paste the Page ID and Page token for Facebook. For Instagram, paste the Instagram ID and **the same Page token**.

Because only you (an admin of the Meta app) use it, the app can stay in development mode. No App Review is needed.
</details>

<details><summary><b>LinkedIn company page</b></summary>

1. <https://www.linkedin.com/developers/apps> → **Create app**, linked to your company page.
2. **Products** tab → request **Community Management API**. LinkedIn reviews this, which can take days and asks for business details.
3. Once approved: **Auth** tab → OAuth 2.0 tools → create a token with scopes `w_organization_social r_organization_social`.
4. Your **Organization ID** is the number in your page's admin URL: `linkedin.com/company/<NUMBER>/admin`.
5. Tokens last **60 days**. Make a calendar reminder to paste a new one.
6. LinkedIn changes its API version monthly. If posts fail with a version error, set `LINKEDIN_VERSION=YYYYMM` (a recent month) in `functions/.env` and redeploy.
</details>

<details><summary><b>Threads</b></summary>

In your Meta app add the **Threads API** use case with `threads_basic, threads_content_publish`.
Generate a token for your Threads account in the use-case settings, then exchange it for a
**long-lived token** (`GET https://graph.threads.net/access_token?grant_type=th_exchange_token&client_secret=APP_SECRET&access_token=SHORT_TOKEN`).
Your **user ID** comes from `GET https://graph.threads.net/v1.0/me?access_token=...`.
The backend refreshes this token automatically every night.
</details>

<details><summary><b>Pinterest</b></summary>

Pinterest must be a **business account**. At <https://developers.pinterest.com> → **My apps → Connect app**.
Once approved for Standard access, use the OAuth flow with scopes `boards:read, pins:write`
to get a **refresh token**. Paste the App ID, App secret and refresh token. The **Board ID**
comes from `GET https://api.pinterest.com/v5/boards`.
</details>

<details><summary><b>Bluesky</b> (2 minutes)</summary>

Bluesky app → Settings → Privacy and security → **App passwords → Add**. Paste your handle and that app password.
</details>

<details><summary><b>Mastodon</b> (2 minutes)</summary>

On your Mastodon server: Preferences → **Development → New application**, with scopes `write:statuses write:media`. Copy **Your access token**.
</details>

<details><summary><b>Tumblr</b></summary>

<https://www.tumblr.com/oauth/apps> → register an app. Use OAuth 2 (authorize URL
`https://www.tumblr.com/oauth2/authorize?client_id=...&response_type=code&scope=write offline_access&state=x`,
then exchange the code at `https://api.tumblr.com/v2/oauth2/token`) to get a **refresh token**.
The backend saves each new refresh token Tumblr hands back.
</details>

<details><summary><b>Telegram channel</b> (5 minutes)</summary>

Message **@BotFather** → `/newbot` → copy the **bot token**. Add the bot to your channel as an
**admin** who can post. Channel = `@yourchannelname`.
</details>

<details><summary><b>Google Business Profile</b> (very useful for searches in India)</summary>

1. Create and verify your profile at <https://business.google.com>.
2. In Google Cloud (same project as Firebase), request API access with the form at
   <https://developers.google.com/my-business/content/prereqs>. Approval takes a few days.
3. Enable the **My Business** APIs, create an **OAuth client** (Web), and use the
   [OAuth Playground](https://developers.google.com/oauthplayground) (⚙ → use your own client)
   with scope `https://www.googleapis.com/auth/business.manage` to get a **refresh token**.
4. Account and location IDs come from
   `GET https://mybusinessaccountmanagement.googleapis.com/v1/accounts` and
   `GET https://mybusinessbusinessinformation.googleapis.com/v1/accounts/{id}/locations?readMask=name`.
</details>

---

## Using the app

1. **New post:** add a title, your text, an optional link and an image (JPG works everywhere).
2. **Keywords:** the first keyword is your main one. The app suggests India-focused ones such as *AI filmmaking India*, and keywords become hashtags automatically (15 on Instagram, 3 on LinkedIn, 1 on Threads…).
3. **Where to post:** tap the platforms you want.
4. **Google search (SEO) panel:** appears when *Website blog* is ticked. Aim for 6/6 ticks. Use **Customise text per platform → Website article** to write a longer article for the blog while keeping social posts short.
5. **Post now** or **Schedule**. Scheduled posts go out within 5 minutes of the chosen time.
6. **Posts tab:** see each platform's result. Tap a post for links and errors, and use **Retry failed platforms**. Platforms that already worked are never posted twice.

---

## Getting found on Google in India: the checklist

The app does the steady publishing. These one-time steps make Google notice:

- [ ] **Google Search Console** (<https://search.google.com/search-console>): add your domain and submit `https://yourdomain.com/blog/sitemap.xml`.
- [ ] **Google Business Profile**: create and verify it with your city and category (e.g. *Video production service*), then connect it in the app.
- [ ] **Homepage title and description**: in your `index.html` `<head>`, for example:
  `<title>Virtual Film Production | AI Filmmaking Studio in India</title>` and
  `<meta name="description" content="AI filmmaking and virtual production for ads, music videos and films. Based in <City>, working across India.">`
- [ ] Make one page about **AI filmmaking services in India** and link to it from your articles.
- [ ] Get listed on film and creative directories and Indian startup and agency lists; those links build trust with Google.
- [ ] Post **2–3 real articles a week**: behind the scenes, case studies, "how we made…". Original, useful posts rank; copied or thin ones don't.

Expect results in months, not days. Smaller phrases such as *AI ad film production India*
usually rank first, and broader terms like *AI filmmaking* follow as the site gains authority.

---

## Files

```
lib/                    Android app (Flutter)
  screens/              login, new post, posts list, settings
  widgets/seo_panel.dart
  models/channel.dart   the platform list (add one here + in functions/publishers.js)
functions/              backend (Firebase Cloud Functions, Mumbai region)
  index.js              publishing + 5-minute scheduler
  publishers.js         one function per platform
  text.js               fits text and hashtags to each platform
  blog.js               SEO blog pages, sitemap, RSS, homepage feed
website/latest-posts.js snippet for your HTML homepage
firestore.rules, storage.rules   who can use the app
```

**Something failed?** The error is shown in the Posts tab. For more detail, run `firebase functions:log`.

## Phase 2 (next)
Ad campaigns from the app (Meta and LinkedIn ads with India targeting, budgets and a
results dashboard), YouTube and Instagram Reels for video, and an AI helper that
drafts captions and articles from a few notes.
