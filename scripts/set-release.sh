#!/usr/bin/env bash
# Record a new public morna-db release in VERSION, CHANGELOG.md, the
# README's "Current release" line and its release badge. bin/SHA256SUMS is written separately by
# scripts/make-manifest.sh. Run by .github/workflows/release.yml; safe to run
# by hand to preview the change.
# Usage: scripts/set-release.sh <release> <binary version> <url> <sha256> <target> <date YYYY-MM-DD>
#   e.g. scripts/set-release.sh 0.1.0 0.1.0 https://.../morna-db 6ac8...33ca linux-x86_64-v3 2026-12-08
set -euo pipefail
[ $# -eq 6 ] || { sed -n '2,8p' "$0"; exit 1; }
release=$1; binary_version=$2; url=$3; sha=$4; target=$5; date=$6
[[ $release =~ ^[0-9]+\.[0-9]+\.[0-9]+([-+][0-9A-Za-z.-]+)?$ ]] || { echo "release must look like 1.2.3"; exit 1; }
[[ $binary_version =~ ^[0-9A-Za-z.+-]+$ ]] || { echo "binary version has unexpected characters"; exit 1; }
[[ $url =~ ^https://[^[:space:]\`\<\>\"\']+$ ]] || { echo "url must be https:// with no spaces or quotes"; exit 1; }
[[ $sha =~ ^[0-9a-f]{64}$ ]] || { echo "sha256 must be 64 lower-case hex digits"; exit 1; }
[[ $target =~ ^[0-9A-Za-z._-]+$ ]] || { echo "target has unexpected characters"; exit 1; }
[[ $date =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}$ ]] || { echo "date must be YYYY-MM-DD"; exit 1; }
cd "$(dirname "$0")/.." || exit 1

python3 - "$release" "$binary_version" "$url" "$sha" "$target" "$date" <<'PY'
import re
import sys
from pathlib import Path

release, binary_version, url, sha, target, date = sys.argv[1:]

version = Path('VERSION')
values = {'MORNA_RELEASE': release, 'MORNA_DB_VERSION': binary_version, 'MORNA_DB_URL': url,
          'MORNA_DB_SHA256': sha, 'MORNA_DB_TARGET': target, 'MORNA_RELEASE_DATE': date}
lines = version.read_text().splitlines()
seen = set()
for i, line in enumerate(lines):
    key = line.split('=', 1)[0]
    if key in values:
        lines[i] = f'{key}={values[key]}'
        seen.add(key)
missing = set(values) - seen
if missing:
    sys.exit(f'VERSION lacks {sorted(missing)}')
version.write_text('\n'.join(lines) + '\n')

readme = Path('README.md')
text = readme.read_text(encoding='utf-8')
prints = '' if binary_version == release else f', `morna-db --version` prints `{binary_version}`'
line = (f'Current release: **{release}** ({date}){prints}, '
        f'{target}, [download]({url}), sha256 `{sha}`')
new, n = re.subn(r'(<!-- current-release -->\n).*?(\n<!-- /current-release -->)',
                 lambda m: m.group(1) + line + m.group(2), text, flags=re.S)
if n != 1:
    sys.exit('README.md has no <!-- current-release --> block')
page = url.rsplit('/', 1)[0].replace('/releases/download/', '/releases/tag/')
badge = (f'<a href="{page}"><img src="https://img.shields.io/badge/release-'
         f'{release.replace("-", "--")}-brightgreen" alt="Release {release}"></a>')
new, n = re.subn(r'(<!-- release-badge -->).*?(<!-- /release-badge -->)',
                 lambda m: m.group(1) + badge + m.group(2), new, flags=re.S)
if n != 1:
    sys.exit('README.md has no <!-- release-badge --> block')
readme.write_text(new, encoding='utf-8')

changelog = Path('CHANGELOG.md')
text = changelog.read_text(encoding='utf-8')
if f'\n## {release} (' in text:
    print(f'CHANGELOG.md already has {release}; left as is')
else:
    marker = '<!-- new releases are added below this line -->\n'
    if marker not in text:
        sys.exit('CHANGELOG.md has no insertion marker')
    entry = (f'\n## {release} ({date})\n\n'
             f'- Binary: `morna-db`, prints `morna-db {binary_version}`.\n'
             f'- Target: {target}.\n'
             f'- Download: {url}\n'
             f'- SHA-256: `{sha}`\n')
    changelog.write_text(text.replace(marker, marker + entry, 1), encoding='utf-8')
PY
echo "VERSION, README.md and CHANGELOG.md set to $release"
