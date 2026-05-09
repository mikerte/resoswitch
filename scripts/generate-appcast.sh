#!/bin/sh
set -eu

APP_NAME="$1"
VERSION="$2"
ARTIFACT_PATH="$3"
APPCAST_PATH="$4"

ARTIFACT_NAME="$(basename "$ARTIFACT_PATH")"
GITHUB_REPOSITORY="${GITHUB_REPOSITORY:-mikerte/resoswitch}"
PUBLISH_URL="https://github.com/$GITHUB_REPOSITORY/releases/download/v$VERSION/$ARTIFACT_NAME"
LENGTH="$(wc -c < "$ARTIFACT_PATH" | tr -d ' ')"
SHA256="$(shasum -a 256 "$ARTIFACT_PATH" | awk '{print $1}')"
PUB_DATE="$(date -Ru)"

cat > "$APPCAST_PATH" <<EOF
<?xml version="1.0" encoding="utf-8"?>
<rss version="2.0" xmlns:sparkle="http://www.andymatuschak.org/xml-namespaces/sparkle">
  <channel>
    <title>$APP_NAME Updates</title>
    <link>https://github.com/$GITHUB_REPOSITORY/releases</link>
    <description>Release feed for $APP_NAME.</description>
    <item>
      <title>$APP_NAME $VERSION</title>
      <sparkle:version>$VERSION</sparkle:version>
      <sparkle:shortVersionString>$VERSION</sparkle:shortVersionString>
      <pubDate>$PUB_DATE</pubDate>
      <enclosure
        url="$PUBLISH_URL"
        sparkle:os="macos"
        sparkle:sha256="$SHA256"
        length="$LENGTH"
        type="application/octet-stream" />
    </item>
  </channel>
</rss>
EOF

echo "Created $APPCAST_PATH"
