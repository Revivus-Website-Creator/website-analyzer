# Revivus Website Analyzer (Docker Image)

A lightweight website analyzer you can run from any machine with Docker (or locally as a shell script).  
It performs **basic technical, SEO, and performance checks** on a given URL and prints a human-readable report in your terminal.

This image is part of **[Revivus](https://revivus.app)** – a service that rebuilds outdated websites into modern, high-converting versions automatically.

---

## 🚀 Features

- ✅ HTTP status & load time (via `curl`)
- ✅ HTTPS usage check
- ✅ Basic SEO audit:
  - `<title>` presence & length
  - meta description presence & length
  - H1, H2, H3 hierarchy check
  - canonical URL detection
  - robots meta (`index` / `noindex`)
  - `lang` attribute and `charset` check
  - favicon detection
  - Structured Data (JSON-LD) detection
  - approximate word count
- ✅ Mobile-friendliness indicators:
  - `viewport` meta tag
  - CSS `@media` queries (responsive design hint)
- ✅ Accessibility & image hygiene:
  - total `<img>` tags
  - images with `alt` attributes
- ✅ Asset & potential performance clues:
  - number of CSS files
  - number of JS files
- 🛡 **Security Headers**:
  - Checks for `Strict-Transport-Security`, `Content-Security-Policy`, etc.
- 👍 **Social Media Tags**:
  - Checks for Open Graph (`og:title`, etc.) and Twitter Cards.
- 🔒 **SSL Certificate**:
  - Checks certificate expiry date.
- 🗺 **Sitemap**:
  - Detects sitemap in `robots.txt` or standard location.
- 🛠 **Technology Detection**:
  - Detects CMS (WordPress, Shopify, etc.)
  - Detects Frameworks (React, Vue, Next.js, etc.)
  - Detects Analytics (Google Analytics, Segment, etc.)
  - Detects Server software
- ⚡ **PageSpeed Insights**:
  - Fetches real-time Core Web Vitals from Google
  - Performance Score
  - FCP, LCP, TBT, CLS, Speed Index

It’s **not a full Lighthouse replacement**, but a fast first-pass audit to see if a site looks modern and search-friendly.

---

## 🧪 Quick start

### Local Script

Requirements: `curl`, `jq`

```bash
./analyzer.sh https://example.com
```

#### 🔑 Avoiding API Limits

If you see "Quota exceeded" errors, you can provide a Google PageSpeed Insights API key:

1. Get a key here: [Get API Key](https://developers.google.com/speed/docs/insights/v5/get-started)
2. Run with the key:

```bash
PSI_API_KEY="your_api_key" ./analyzer.sh https://example.com
```
