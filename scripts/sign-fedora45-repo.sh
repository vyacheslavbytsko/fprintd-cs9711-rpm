#!/usr/bin/env bash
set -euo pipefail
shopt -s nullglob

: "${RPM_SIGNING_KEY:?Set the CS9711_RPM_SIGNING_KEY signing secret}"
fingerprint=F97A6640E242402FC49E8524CFC679241783A137
signing_dir=$(mktemp -d)
export GNUPGHOME="$signing_dir/gnupg"
install -dm0700 "$GNUPGHOME"
trap 'gpgconf --kill all; rm -rf -- "$signing_dir"' EXIT
printf '%s\n' "$RPM_SIGNING_KEY" | gpg --batch --import
unset RPM_SIGNING_KEY
key_fingerprint=$(gpg --batch --with-colons --fingerprint --list-secret-keys "$fingerprint" |
    awk -F: '$1 == "fpr" && !primary { primary = $10 } END { print primary }')
test "$key_fingerprint" = "$fingerprint"
public_key="$signing_dir/rpm-signing-key.asc"
gpg --batch --armor --export "$fingerprint" > "$public_key"
test -s "$public_key"

binary=(unsigned/binary/fprintd-cs9711-*.x86_64.rpm)
source_rpm=(unsigned/source/fprintd-cs9711-*.src.rpm)
test "${#binary[@]}" = 1
test "${#source_rpm[@]}" = 1

rpmsign --define '_openpgp_sign gpg' --key-id "$fingerprint" --addsign "${binary[0]}" "${source_rpm[0]}"
rpm --root "$signing_dir" --import "$public_key"
rpm --root "$signing_dir" --checksig "${binary[0]}" "${source_rpm[0]}"

install -Dm0644 "${binary[0]}" "site/fedora/45/x86_64/Packages/${binary[0]##*/}"
install -Dm0644 "${source_rpm[0]}" "site/source/${source_rpm[0]##*/}"
install -m0644 unsigned/source/fprintd-cs9711.spec site/source/
install -m0644 fprintd-cs9711.repo "$public_key" site/
sed -e "s|Packages/fprintd-cs9711-[^\"]*\.x86_64\.rpm|Packages/${binary[0]##*/}|" \
    -e "s|source/fprintd-cs9711-[^\"]*\.src\.rpm|source/${source_rpm[0]##*/}|" index.html > site/index.html
touch site/.nojekyll
(cd site/source && sha256sum -- *.src.rpm *.spec ../fedora/45/x86_64/Packages/*.rpm > SHA256SUMS.sha256)
createrepo_c site/fedora/45/x86_64
gpg --batch --local-user "$fingerprint" --armor --detach-sign site/fedora/45/x86_64/repodata/repomd.xml
gpg --batch --verify site/fedora/45/x86_64/repodata/repomd.xml.asc site/fedora/45/x86_64/repodata/repomd.xml
dnf -y --repofrompath=cs9711,"file://$PWD/site/fedora/45/x86_64" --repo=cs9711 \
    --setopt=cs9711.repo_gpgcheck=1 --setopt=cs9711.pkg_gpgcheck=1 \
    --setopt=cs9711.gpgkey="file://$PWD/site/rpm-signing-key.asc" \
    repoquery fprintd-cs9711 | grep '^fprintd-cs9711-'
