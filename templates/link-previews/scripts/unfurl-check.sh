#!/usr/bin/env bash
# unfurl-check.sh: check that public pages produce a rich link-preview card.
#
# Fetches each URL the way link-preview bots do (Facebook, X/Twitter, Slack,
# iMessage user agents), then checks the raw HTML for the Open Graph and
# Twitter card tags, and fetches og:image to check it is absolute, public,
# an image, small enough and 1200x630.
#
# Usage: scripts/unfurl-check.sh [--quiet] <url> [url...]
#   --quiet   print only WARN/FAIL lines and the per-URL result
# Exit: 0 all pass (warnings allowed), 1 any check failed, 2 usage error.
#
# Needs curl and perl. Image dimensions come from sips (macOS), else file(1),
# else python3; if none can read them the dimension check is a warning.
# bash 3.2 safe.
set -uo pipefail

QUIET=0
URLS=()
for a in "$@"; do
  case "$a" in
    --quiet) QUIET=1 ;;
    -h|--help) sed -n '2,16p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    -*) echo "unknown flag: $a" >&2; exit 2 ;;
    *) URLS+=("$a") ;;
  esac
done
if [ "${#URLS[@]}" -eq 0 ]; then
  echo "usage: $0 [--quiet] <url> [url...]" >&2
  exit 2
fi
for tool in curl perl; do
  command -v "$tool" >/dev/null 2>&1 || { echo "missing required tool: $tool" >&2; exit 2; }
done

# name|user agent. The iMessage one is what Messages sends when it builds a
# rich link on the sender's device.
UAS=(
  "facebookexternalhit|facebookexternalhit/1.1 (+http://www.facebook.com/externalhit_uatext.php)"
  "Twitterbot|Twitterbot/1.0"
  "Slackbot|Slackbot-LinkExpanding 1.0 (+https://api.slack.com/robots)"
  "iMessage|Mozilla/5.0 (Macintosh; Intel Mac OS X 10_11_1) AppleWebKit/601.2.4 (KHTML, like Gecko) Version/9.0.1 Safari/601.2.4 facebookexternalhit/1.1 Facebot Twitterbot/1.0"
)
TTFB_WARN=2
IMG_WARN_BYTES=1048576   # 1 MB: some clients drop or skip slow images
IMG_FAIL_BYTES=5242880   # 5 MB: Facebook/X/iMessage drop the image

TMP=$(mktemp -d "${TMPDIR:-/tmp}/unfurl.XXXXXX")
trap 'rm -rf "$TMP"' EXIT

TOTAL_FAIL=0
NF=0; NW=0

say()  { [ "$QUIET" -eq 1 ] || printf '  PASS  %s\n' "$*"; }
warn() { printf '  WARN  %s\n' "$*"; NW=$((NW+1)); }
fail() { printf '  FAIL  %s\n' "$*"; NF=$((NF+1)); }
info() { [ "$QUIET" -eq 1 ] || printf '        %s\n' "$*"; }

# Parse <title>, <meta> and <link rel=canonical> from an HTML file into
# "key<TAB>value" lines. Keys: title, description, canonical, og:*, twitter:*.
parse_tags() {
  perl -0777 -ne '
    sub dec { my $s = shift; $s =~ s/&amp;/&/g; $s =~ s/&quot;/"/g; $s =~ s/&#39;|&#x27;|&apos;/\x27/g;
              $s =~ s/&lt;/</g; $s =~ s/&gt;/>/g; $s =~ s/\s+/ /g; $s =~ s/^ | $//g; return $s; }
    sub attr { my ($tag, $name) = @_;
               return $1 if $tag =~ /\b\Q$name\E\s*=\s*"([^"]*)"/is;
               return $1 if $tag =~ /\b\Q$name\E\s*=\s*\x27([^\x27]*)\x27/is;
               return $1 if $tag =~ /\b\Q$name\E\s*=\s*([^\s>"\x27]+)/is;
               return undef; }
    my ($head) = /^(.*?<\/head>)/is; $head = $_ unless defined $head;
    if ($head =~ /<title[^>]*>(.*?)<\/title>/is) { print "title\t", dec($1), "\n"; }
    while ($head =~ /(<meta\b[^>]*>)/gis) {
      my $t = $1; my $k = attr($t, "property") // attr($t, "name"); my $v = attr($t, "content");
      next unless defined $k && defined $v; $k = lc $k;
      next unless $k =~ /^(og:|twitter:|description$)/;
      print "$k\t", dec($v), "\n";
    }
    while ($head =~ /(<link\b[^>]*>)/gis) {
      my $t = $1; my $r = attr($t, "rel") // "";
      print "canonical\t", dec(attr($t, "href") // ""), "\n" if lc($r) eq "canonical";
    }
  ' "$1"
}

# First value for a key in a parsed tag file.
tag() { awk -F '\t' -v k="$2" '$1 == k { sub(/^[^\t]*\t/, ""); print; exit }' "$1"; }

# Fetch $1 with UA $2 into $3 (body) and $3.h (headers). Prints
# "code ttfb redirects content_type size".
fetch() {
  curl -sS -L --max-redirs 5 --max-time 20 --compressed -A "$2" \
    -o "$3" -D "$3.h" \
    -w '%{http_code} %{time_starttransfer} %{num_redirects} %{content_type} %{size_download}' \
    "$1" 2>"$3.err" || true
}

# Detect a bot challenge or block page in a fetched body.
challenged() {
  grep -qiE 'cf-chl|challenge-platform|Just a moment\.\.\.|Attention Required! \| Cloudflare|cf-turnstile|captcha-delivery|px-captcha|Access Denied' "$1" 2>/dev/null
}

img_dims() {
  local f="$1" w h out
  if command -v sips >/dev/null 2>&1; then
    out=$(sips -g pixelWidth -g pixelHeight "$f" 2>/dev/null)
    w=$(printf '%s\n' "$out" | awk '/pixelWidth/ {print $2}')
    h=$(printf '%s\n' "$out" | awk '/pixelHeight/ {print $2}')
    if [ -n "$w" ] && [ -n "$h" ]; then echo "$w $h"; return; fi
  fi
  if command -v file >/dev/null 2>&1; then
    out=$(file -b "$f" 2>/dev/null)
    # PNG: "1200 x 630"; JPEG: "density 72x72, ..., 1200x630, ..." (take the last)
    w=$(printf '%s\n' "$out" | perl -ne 'my @m = /(\d{2,5}) ?x ?(\d{2,5})/g; print "$m[-2] $m[-1]" if @m')
    if [ -n "$w" ]; then echo "$w"; return; fi
  fi
  if command -v python3 >/dev/null 2>&1 && python3 -c 1 >/dev/null 2>&1; then
    python3 -I - "$f" <<'PY' 2>/dev/null && return
import struct, sys
d = open(sys.argv[1], 'rb').read()
if d[:8] == b'\x89PNG\r\n\x1a\n':
    print(*struct.unpack('>II', d[16:24])); sys.exit(0)
if d[:2] == b'\xff\xd8':
    i = 2
    while i < len(d):
        if d[i] != 0xFF: i += 1; continue
        m = d[i+1]
        if m in (0xC0, 0xC1, 0xC2, 0xC3, 0xC5, 0xC6, 0xC7, 0xC9, 0xCA, 0xCB, 0xCD, 0xCE, 0xCF):
            h, w = struct.unpack('>HH', d[i+5:i+9]); print(w, h); sys.exit(0)
        i += 2 + struct.unpack('>H', d[i+2:i+4])[0]
sys.exit(1)
PY
  fi
  echo ""
}

check_image() {
  local label="$1" img="$2" declared_w="$3" declared_h="$4"
  case "$img" in
    https://*) say "$label is absolute https: $img" ;;
    http://*) fail "$label is http, not https: $img"; return ;;
    "") return ;;
    *) fail "$label is not an absolute URL (bots do not resolve relative paths): $img"; return ;;
  esac
  local entry name ua r code ttfb redir ctype size f dims w h first=1
  for entry in "${UAS[@]}"; do
    name=${entry%%|*}; ua=${entry#*|}
    f="$TMP/img.$name"
    r=$(fetch "$img" "$ua" "$f")
    read -r code ttfb redir ctype size <<<"$r"
    if [ "$code" != "200" ]; then
      fail "$label fetch as $name: HTTP ${code:-none} $(head -c 200 "$f.err" 2>/dev/null)"
      continue
    fi
    if [ "${redir:-0}" -gt 0 ]; then
      warn "$label fetch as $name: $redir redirect(s); point og:image at the final URL"
    fi
    case "$ctype" in
      image/*) ;;
      *) fail "$label fetch as $name: content-type '$ctype', not an image (login page or challenge?)"; continue ;;
    esac
    if [ "$first" -eq 1 ]; then
      first=0
      say "$label fetch as $name: 200, $ctype, $size bytes"
      case "$ctype" in
        image/jpeg|image/png) ;;
        *) warn "$label is $ctype; JPEG or PNG is the safe choice for every client" ;;
      esac
      if [ "$size" -gt "$IMG_FAIL_BYTES" ]; then
        fail "$label is $size bytes, over 5 MB; clients drop it"
      elif [ "$size" -gt "$IMG_WARN_BYTES" ]; then
        warn "$label is $size bytes, over 1 MB; aim for 100-300 KB"
      else
        say "$label size under 1 MB"
      fi
      dims=$(img_dims "$f")
      if [ -z "$dims" ]; then
        warn "$label dimensions unreadable (no sips, file or python3 could parse it)"
      else
        read -r w h <<<"$dims"
        if [ "$w" -lt 600 ] || [ "$h" -lt 315 ]; then
          fail "$label is ${w}x${h}; under 600x315 most clients show a small card or none"
        elif [ "$w" != "1200" ] || [ "$h" != "630" ]; then
          warn "$label is ${w}x${h}, not 1200x630 (1.91:1); clients may crop it"
        else
          say "$label is 1200x630"
        fi
        if [ -n "$declared_w" ] && [ -n "$declared_h" ] && { [ "$declared_w" != "$w" ] || [ "$declared_h" != "$h" ]; }; then
          warn "og:image:width/height say ${declared_w}x${declared_h}, image is ${w}x${h}"
        fi
      fi
    else
      say "$label fetch as $name: 200, $ctype"
    fi
  done
}

check_url() {
  local url="$1" entry name ua r code ttfb redir ctype size body tags first=1 slow
  NF=0; NW=0
  echo "== $url"
  tags="$TMP/tags"
  : >"$tags"
  for entry in "${UAS[@]}"; do
    name=${entry%%|*}; ua=${entry#*|}
    body="$TMP/page.$name"
    r=$(fetch "$url" "$ua" "$body")
    read -r code ttfb redir ctype size <<<"$r"
    ttfb=$(printf "%.2f" "${ttfb:-0}")
    if [ "$code" != "200" ]; then
      fail "page fetch as $name: HTTP ${code:-none} $(head -c 200 "$body.err" 2>/dev/null)"
      if challenged "$body"; then info "body looks like a bot challenge/WAF block page; allow this UA"; fi
      continue
    fi
    if challenged "$body" && ! grep -qi 'og:title' "$body"; then
      fail "page fetch as $name: 200 but body is a bot challenge page, not the article"
      continue
    fi
    slow=$(awk -v t="$ttfb" -v lim="$TTFB_WARN" 'BEGIN { print (t > lim) ? 1 : 0 }')
    if [ "$slow" -eq 1 ]; then
      warn "page fetch as $name: time to first byte ${ttfb}s (over ${TTFB_WARN}s; some bots give up)"
    else
      say "page fetch as $name: 200 in ${ttfb}s"
    fi
    [ "${redir:-0}" -gt 0 ] && warn "page fetch as $name: $redir redirect(s) before the page"
    if [ "$first" -eq 1 ]; then
      first=0
      parse_tags "$body" >"$tags"
    else
      # Same page for every bot: a UA-specific variant without tags is a failure.
      if [ -n "$(tag "$tags" og:image)" ] && ! grep -qiE '(property|name)=["'\'']?og:image' "$body"; then
        fail "page as $name has no og:image though the first bot got one (UA-specific page?)"
      fi
    fi
  done
  if [ ! -s "$tags" ]; then
    if [ "$first" -eq 1 ]; then
      fail "no bot could fetch the page; nothing else checked"
    else
      fail "no title or meta tags in the raw HTML (set by JavaScript? bots do not run it)"
    fi
    finish "$url"; return
  fi

  local k v
  for k in title description og:title og:description og:url og:type og:site_name og:image \
           og:image:width og:image:height og:image:alt \
           twitter:card twitter:title twitter:description twitter:image twitter:image:alt; do
    v=$(tag "$tags" "$k")
    if [ -z "$v" ]; then
      case "$k" in
        twitter:title|twitter:description|twitter:image|twitter:image:alt)
          fail "missing $k (X falls back to og:*; set it so every client gets the same card)" ;;
        *) fail "missing $k" ;;
      esac
    else
      say "$k: $(printf '%s' "$v" | cut -c1-90)"
    fi
  done

  v=$(tag "$tags" twitter:card)
  [ -n "$v" ] && [ "$v" != "summary_large_image" ] && fail "twitter:card is '$v', want summary_large_image"

  v=$(tag "$tags" og:url)
  case "$v" in
    https://*) [ "${v%/}" != "${url%/}" ] && warn "og:url ($v) differs from the URL checked; fine only if it is the canonical" ;;
    "") ;;
    *) fail "og:url is not an absolute https URL: $v" ;;
  esac
  local canon; canon=$(tag "$tags" canonical)
  [ -n "$canon" ] && [ -n "$v" ] && [ "$canon" != "$v" ] && warn "canonical ($canon) and og:url ($v) differ"
  [ -z "$canon" ] && warn "no <link rel=canonical>"

  local ogimg twimg
  ogimg=$(tag "$tags" og:image)
  twimg=$(tag "$tags" twitter:image)
  check_image "og:image" "$ogimg" "$(tag "$tags" og:image:width)" "$(tag "$tags" og:image:height)"
  if [ -n "$twimg" ] && [ "$twimg" != "$ogimg" ]; then
    check_image "twitter:image" "$twimg" "" ""
  fi
  finish "$url"
}

finish() {
  if [ "$NF" -gt 0 ]; then
    echo "  result: FAIL ($NF failed, $NW warnings)"
    TOTAL_FAIL=$((TOTAL_FAIL+1))
  else
    echo "  result: PASS ($NW warnings)"
  fi
  echo
}

for u in "${URLS[@]}"; do
  check_url "$u"
done

if [ "$TOTAL_FAIL" -gt 0 ]; then
  echo "unfurl-check: $TOTAL_FAIL of ${#URLS[@]} URL(s) failed"
  exit 1
fi
echo "unfurl-check: all ${#URLS[@]} URL(s) passed"
