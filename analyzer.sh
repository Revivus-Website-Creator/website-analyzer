#!/bin/sh

URL="$1"

if [ -z "$URL" ]; then
  echo "Usage: analyze <url>"
  echo "Example: analyze https://example.com"
  exit 1
fi

# Check for jq
if ! command -v jq >/dev/null 2>&1; then
  echo "❌ Error: 'jq' is not installed. Please install it to use this tool."
  echo "  - MacOS: brew install jq"
  echo "  - Linux: sudo apt-get install jq"
  exit 1
fi

TMP_HTML="$(mktemp)"
TMP_HEADERS="$(mktemp)"

echo "🔍 Revivus Website Analyzer"
echo "Analyzing: $URL"
echo "--------------------------------------"

# Fetch page with basic timing info
# We fetch headers separately to check for server signatures
HTTP_INFO=$(curl -L -w "HTTP_STATUS:%{http_code}\nTIME_TOTAL:%{time_total}\nSIZE_DOWNLOAD:%{size_download}\n" -D "$TMP_HEADERS" -s "$URL" -o "$TMP_HTML")
CURL_EXIT=$?

if [ "$CURL_EXIT" -ne 0 ]; then
  echo "❌ Error: couldn't fetch the URL. Check that it's reachable."
  rm -f "$TMP_HTML" "$TMP_HEADERS"
  exit 1
fi

# Sanitize HTML to prevent sed "illegal byte sequence" errors on some systems
if command -v iconv >/dev/null 2>&1; then
  mv "$TMP_HTML" "$TMP_HTML.raw"
  iconv -c -f utf-8 -t utf-8 "$TMP_HTML.raw" > "$TMP_HTML"
  rm -f "$TMP_HTML.raw"
fi

STATUS_CODE=$(echo "$HTTP_INFO" | sed -n 's/^HTTP_STATUS://p')
TIME_TOTAL=$(echo "$HTTP_INFO" | sed -n 's/^TIME_TOTAL://p')
SIZE_DOWNLOAD=$(echo "$HTTP_INFO" | sed -n 's/^SIZE_DOWNLOAD://p')

echo "📡 HTTP"
echo "  • Status code: $STATUS_CODE"
echo "  • Total load time: ${TIME_TOTAL}s"
echo "  • Downloaded size: ${SIZE_DOWNLOAD} bytes"
echo

# Basic HTTPS hint
echo "🔐 HTTPS"
case "$URL" in
  https://*)
    echo "  • ✅ URL uses HTTPS"
    ;;
  http://*)
    echo "  • ⚠️ URL uses HTTP, consider redirecting to HTTPS"
    ;;
  *)
    echo "  • ℹ️ Could not determine protocol from URL string"
    ;;
esac
echo

# Read some HTML-based signals
TITLE=$(grep -i "<title" "$TMP_HTML" | head -n1 | sed 's/.*<title[^>]*>\(.*\)<\/title>.*/\1/I')
TITLE_LEN=$(printf "%s" "$TITLE" | wc -c | tr -d ' ')

META_DESC=$(grep -i '<meta[^>]*name=["'\'']description["'\'']' "$TMP_HTML" | head -n1 | sed 's/.*content=["'\'']\([^"'\'']*\).*/\1/I')
META_DESC_LEN=$(printf "%s" "$META_DESC" | wc -c | tr -d ' ')

VIEWPORT=$(grep -i 'name=["'\'']viewport["'\'']' "$TMP_HTML" | head -n1)

H1_COUNT=$(grep -i "<h1" "$TMP_HTML" | wc -l | tr -d ' ')
H2_COUNT=$(grep -i "<h2" "$TMP_HTML" | wc -l | tr -d ' ')
H3_COUNT=$(grep -i "<h3" "$TMP_HTML" | wc -l | tr -d ' ')

CANONICAL=$(grep -i 'rel=["'\'']canonical["'\'']' "$TMP_HTML" | head -n1)

ROBOTS_META=$(grep -i '<meta[^>]*name=["'\'']robots["'\'']' "$TMP_HTML" | head -n1)

LANG_ATTR=$(grep -i "<html" "$TMP_HTML" | grep -i "lang=")
CHARSET=$(grep -i "<meta" "$TMP_HTML" | grep -i "charset=")
FAVICON=$(grep -i "<link" "$TMP_HTML" | grep -i "rel=[\"']\?.*icon[\"']\?")
JSON_LD=$(grep -i "application/ld+json" "$TMP_HTML")

IMG_TOTAL=$(grep -i "<img" "$TMP_HTML" | wc -l | tr -d ' ')
IMG_WITH_ALT=$(grep -iE "<img[^>]*alt=" "$TMP_HTML" | wc -l | tr -d ' ')

CSS_LINKS=$(grep -iE "<link[^>]*rel=[\"']stylesheet[\"']" "$TMP_HTML" | wc -l | tr -d ' ')
JS_SCRIPTS=$(grep -i "<script" "$TMP_HTML" | grep -i "src=" | wc -l | tr -d ' ')

MEDIA_QUERIES=$(grep -ic "@media" "$TMP_HTML" 2>/dev/null)

# Rough text length for content hint
TEXT_LENGTH=$(sed 's/<[^>]*>//g' "$TMP_HTML" | tr -d '\n' | wc -w | tr -d ' ')

echo "🧱 Basic SEO"
if [ -n "$TITLE" ]; then
  echo "  • Title: \"$TITLE\""
  echo "    Length: ${TITLE_LEN} chars (recommended ~30–60)"
else
  echo "  • ⚠️ No <title> tag found"
fi

if [ -n "$META_DESC" ]; then
  echo "  • Meta description length: ${META_DESC_LEN} chars (recommended ~80–160)"
else
  echo "  • ⚠️ No meta description found"
fi

echo "  • H1 tags found: $H1_COUNT (recommended: 1 main H1)"
echo "  • H2 tags found: $H2_COUNT"
echo "  • H3 tags found: $H3_COUNT"

if [ "$H1_COUNT" -eq 0 ] && [ "$H2_COUNT" -gt 0 ]; then
  echo "    ⚠️ Warning: H2 tags found but no H1. Ensure proper heading hierarchy."
fi

if [ -n "$CANONICAL" ]; then
  echo "  • ✅ Canonical URL defined"
else
  echo "  • ⚠️ No canonical link tag found"
fi

if echo "$ROBOTS_META" | grep -qi "noindex"; then
  echo "  • ⚠️ robots meta: page is set to NOINDEX"
elif [ -n "$ROBOTS_META" ]; then
  echo "  • ✅ robots meta tag present"
else
  echo "  • ℹ️ No robots meta tag found"
fi

if [ -n "$LANG_ATTR" ]; then
  echo "  • ✅ HTML lang attribute present"
else
  echo "  • ⚠️ HTML lang attribute missing (important for accessibility/SEO)"
fi

if [ -n "$CHARSET" ]; then
  echo "  • ✅ Charset defined"
else
  echo "  • ⚠️ Charset definition not found"
fi

if [ -n "$FAVICON" ]; then
  echo "  • ✅ Favicon detected"
else
  echo "  • ⚠️ No favicon link tag found"
fi

if [ -n "$JSON_LD" ]; then
  echo "  • ✅ Structured Data (JSON-LD) detected"
else
  echo "  • ℹ️ No JSON-LD structured data found"
fi

echo "  • Approx. word count: $TEXT_LENGTH (low content if < 300 words)"
echo

echo "📱 Mobile"
if [ -n "$VIEWPORT" ]; then
  echo "  • ✅ viewport meta tag present (mobile friendly hint)"
else
  echo "  • ⚠️ No viewport meta tag (page may not be mobile friendly)"
fi

if [ "$MEDIA_QUERIES" -gt 0 ]; then
  echo "  • ✅ CSS media queries detected ($MEDIA_QUERIES occurrences)"
else
  echo "  • ℹ️ No @media queries detected (may not use responsive CSS)"
fi
echo

echo "📦 Assets & potential performance issues"
echo "  • Stylesheets linked: $CSS_LINKS"
echo "  • JS files linked: $JS_SCRIPTS"
echo "  • Images found: $IMG_TOTAL"
echo "  • Images with alt attribute: $IMG_WITH_ALT"
if [ "$IMG_TOTAL" -gt 0 ]; then
  ALT_PCT=$((IMG_WITH_ALT * 100 / IMG_TOTAL))
  echo "    → ~$ALT_PCT% of images have alt text (good for accessibility & SEO)"
fi
echo

# ---------------------------------------------------------
# Technology Detection
# ---------------------------------------------------------
echo "🛠 Technologies Detected"

DETECTED_TECHS=""

# Helper to add tech
add_tech() {
  if [ -z "$DETECTED_TECHS" ]; then
    DETECTED_TECHS="$1"
  else
    DETECTED_TECHS="$DETECTED_TECHS, $1"
  fi
}

# CMS / Platforms
if grep -qi "wp-content" "$TMP_HTML" || grep -qi "generator.*WordPress" "$TMP_HTML"; then add_tech "WordPress"; fi
if grep -qi "shopify" "$TMP_HTML"; then add_tech "Shopify"; fi
if grep -qi "wix.com" "$TMP_HTML"; then add_tech "Wix"; fi
if grep -qi "squarespace" "$TMP_HTML"; then add_tech "Squarespace"; fi
if grep -qi "joomla" "$TMP_HTML"; then add_tech "Joomla"; fi
if grep -qi "drupal" "$TMP_HTML"; then add_tech "Drupal"; fi

# Frameworks / Libraries
if grep -qi "react" "$TMP_HTML" || grep -qi "_next" "$TMP_HTML"; then add_tech "React"; fi
if grep -qi "_next" "$TMP_HTML"; then add_tech "Next.js"; fi
if grep -qi "vue" "$TMP_HTML" || grep -qi "_nuxt" "$TMP_HTML"; then add_tech "Vue.js"; fi
if grep -qi "_nuxt" "$TMP_HTML"; then add_tech "Nuxt.js"; fi
if grep -qi "angular" "$TMP_HTML"; then add_tech "Angular"; fi
if grep -qi "svelte" "$TMP_HTML"; then add_tech "Svelte"; fi
if grep -qi "jquery" "$TMP_HTML"; then add_tech "jQuery"; fi
if grep -qi "bootstrap" "$TMP_HTML"; then add_tech "Bootstrap"; fi
if grep -qi "tailwind" "$TMP_HTML"; then add_tech "Tailwind CSS"; fi

# Analytics
if grep -qi "google-analytics.com" "$TMP_HTML" || grep -qi "googletagmanager" "$TMP_HTML"; then add_tech "Google Analytics"; fi
if grep -qi "hotjar" "$TMP_HTML"; then add_tech "Hotjar"; fi
if grep -qi "segment.com" "$TMP_HTML"; then add_tech "Segment"; fi

# Server (from headers)
SERVER_HEADER=$(grep -i "^Server:" "$TMP_HEADERS" | cut -d' ' -f2- | tr -d '\r')
if [ -n "$SERVER_HEADER" ]; then
  add_tech "$SERVER_HEADER (Server)"
fi

if [ -z "$DETECTED_TECHS" ]; then
  echo "  • No specific technologies detected."
else
  echo "  • $DETECTED_TECHS"
fi
echo

# ---------------------------------------------------------
# Security Headers
# ---------------------------------------------------------
echo "🛡 Security Headers"

check_header() {
  if grep -qi "^$1:" "$TMP_HEADERS"; then
    echo "  • ✅ $1 present"
  else
    echo "  • ⚠️ $1 missing"
  fi
}

check_header "Strict-Transport-Security"
check_header "Content-Security-Policy"
check_header "X-Frame-Options"
check_header "X-Content-Type-Options"
check_header "Referrer-Policy"
echo

# ---------------------------------------------------------
# Social Media / Open Graph
# ---------------------------------------------------------
echo "👍 Social Media Tags"

OG_TITLE=$(grep -i '<meta[^>]*property=["'\'']og:title["'\'']' "$TMP_HTML" | head -n1)
OG_DESC=$(grep -i '<meta[^>]*property=["'\'']og:description["'\'']' "$TMP_HTML" | head -n1)
OG_IMAGE=$(grep -i '<meta[^>]*property=["'\'']og:image["'\'']' "$TMP_HTML" | head -n1)
TWITTER_CARD=$(grep -i '<meta[^>]*name=["'\'']twitter:card["'\'']' "$TMP_HTML" | head -n1)

if [ -n "$OG_TITLE" ]; then echo "  • ✅ og:title found"; else echo "  • ⚠️ og:title missing"; fi
if [ -n "$OG_DESC" ]; then echo "  • ✅ og:description found"; else echo "  • ⚠️ og:description missing"; fi
if [ -n "$OG_IMAGE" ]; then echo "  • ✅ og:image found"; else echo "  • ⚠️ og:image missing"; fi
if [ -n "$TWITTER_CARD" ]; then echo "  • ✅ twitter:card found"; else echo "  • ⚠️ twitter:card missing"; fi
echo

# ---------------------------------------------------------
# SSL Certificate
# ---------------------------------------------------------
echo "🔒 SSL Certificate"

if echo "$URL" | grep -q "^https://"; then
  DOMAIN=$(echo "$URL" | sed -e 's|^[^/]*//||' -e 's|/.*$||')
  
  if command -v openssl >/dev/null 2>&1; then
    # Get expiry date
    SSL_DATE=$(echo | openssl s_client -servername "$DOMAIN" -connect "$DOMAIN":443 2>/dev/null | openssl x509 -noout -enddate 2>/dev/null | cut -d= -f2)
    
    if [ -n "$SSL_DATE" ]; then
      echo "  • Expiry Date: $SSL_DATE"
      # Check if expiring within 30 days (rough check)
      # Converting dates in shell is tricky without 'date' command variations (GNU vs BSD).
      # We'll just print the date for now.
    else
      echo "  • ⚠️ Could not retrieve SSL certificate info."
    fi
  else
    echo "  • ℹ️ 'openssl' not found, skipping certificate check."
  fi
else
  echo "  • ℹ️ Not an HTTPS URL, skipping SSL check."
fi
echo

# ---------------------------------------------------------
# Sitemap
# ---------------------------------------------------------
echo "🗺 Sitemap"

# Check robots.txt for Sitemap directive
ROBOTS_URL="${URL%/}/robots.txt"
ROBOTS_CONTENT=$(curl -s -L "$ROBOTS_URL")
SITEMAP_IN_ROBOTS=$(echo "$ROBOTS_CONTENT" | grep -i "^Sitemap:")

if [ -n "$SITEMAP_IN_ROBOTS" ]; then
  echo "  • ✅ Sitemap link found in robots.txt"
  echo "    → $(echo "$SITEMAP_IN_ROBOTS" | head -n1)"
else
  echo "  • ⚠️ No 'Sitemap:' entry found in robots.txt"
  
  # Fallback check for common sitemap.xml
  SITEMAP_URL="${URL%/}/sitemap.xml"
  if curl -s -I "$SITEMAP_URL" | grep -q "HTTP/.* 200"; then
     echo "  • ✅ sitemap.xml found at standard location ($SITEMAP_URL)"
  else
     echo "  • ℹ️ sitemap.xml not found at standard location"
  fi
fi
echo

# ---------------------------------------------------------
# PageSpeed Insights
# ---------------------------------------------------------
echo "⚡ PageSpeed Insights (Mobile Strategy)"
echo "  Requesting Google API... (this may take a few seconds)"

PSI_URL="https://www.googleapis.com/pagespeedonline/v5/runPagespeed?url=$URL&strategy=mobile"

if [ -n "$PSI_API_KEY" ]; then
  PSI_URL="${PSI_URL}&key=${PSI_API_KEY}"
else
  echo "  ℹ️ No PSI_API_KEY found. Using unauthenticated quota (lower limits)."
fi

TMP_PSI="$(mktemp)"
curl -s "$PSI_URL" -o "$TMP_PSI"

# Check if we got a valid JSON response with lighthouseResult
if jq -e '.lighthouseResult' "$TMP_PSI" >/dev/null 2>&1; then
  
  # Extract scores
  PERF_SCORE=$(jq '.lighthouseResult.categories.performance.score * 100 | floor' "$TMP_PSI")
  
  # Core Web Vitals
  FCP=$(jq -r '.lighthouseResult.audits["first-contentful-paint"].displayValue' "$TMP_PSI")
  LCP=$(jq -r '.lighthouseResult.audits["largest-contentful-paint"].displayValue' "$TMP_PSI")
  TBT=$(jq -r '.lighthouseResult.audits["total-blocking-time"].displayValue' "$TMP_PSI")
  CLS=$(jq -r '.lighthouseResult.audits["cumulative-layout-shift"].displayValue' "$TMP_PSI")
  SI=$(jq -r '.lighthouseResult.audits["speed-index"].displayValue' "$TMP_PSI")

  # Colorize Score
  SCORE_ICON="🔴"
  if [ "$PERF_SCORE" -ge 90 ]; then
    SCORE_ICON="🟢"
  elif [ "$PERF_SCORE" -ge 50 ]; then
    SCORE_ICON="🟠"
  fi

  echo "  • Performance Score: $SCORE_ICON $PERF_SCORE / 100"
  echo "  • First Contentful Paint (FCP): $FCP"
  echo "  • Largest Contentful Paint (LCP): $LCP"
  echo "  • Total Blocking Time (TBT): $TBT"
  echo "  • Cumulative Layout Shift (CLS): $CLS"
  echo "  • Speed Index: $SI"

else
  echo "  ⚠️ Failed to retrieve PageSpeed Insights data."
  # Print error message if available
  ERR_MSG=$(jq -r '.error.message // empty' "$TMP_PSI" 2>/dev/null)
  if [ -n "$ERR_MSG" ]; then
    echo "     Error: $ERR_MSG"
  else
    # If jq failed completely, it might be invalid JSON or raw error
    echo "     (Invalid JSON response or connection error)"
  fi
fi
echo

echo "✅ Analysis complete."
echo

rm -f "$TMP_HTML" "$TMP_HEADERS" "$TMP_PSI"

