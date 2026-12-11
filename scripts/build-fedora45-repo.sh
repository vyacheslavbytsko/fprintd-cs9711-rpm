#!/usr/bin/env bash
set -euo pipefail

commit=02b285c9703c38d308fbe47a3c566ef1e7f883ca
upstream=syshlted/libfprint-Chipsailing-CS9711
archive="libfprint-Chipsailing-CS9711-$commit.tar.gz"
archive_sha256=4fb8b7eaa9f22fbc264d8d95aca7745b8c21facd4a0d88bc0701503c0506c9ae
test "$(rpm -E '%{fedora}')" = 45
test "$(uname -m)" = x86_64

buildroot=$(mktemp -d)
export GNUPGHOME="$buildroot/gnupg"
install -dm0700 "$GNUPGHOME"
trap 'gpgconf --kill all; rm -rf "$buildroot"' EXIT

: "${RPM_SIGNING_KEY:?Set the CS9711_RPM_SIGNING_KEY Actions secret}"
fingerprint=F97A6640E242402FC49E8524CFC679241783A137
printf '%s\n' "$RPM_SIGNING_KEY" | gpg --batch --import
unset RPM_SIGNING_KEY
key_fingerprint=$(gpg --batch --with-colons --fingerprint --list-secret-keys "$fingerprint" |
    awk -F: '$1 == "fpr" && !primary { primary = $10 } END { print primary }')
test "$key_fingerprint" = "$fingerprint"
public_key="$buildroot/rpm-signing-key.asc"
gpg --batch --armor --export "$fingerprint" > "$public_key"
test -s "$public_key"
git clone --filter=blob:none --no-checkout "https://github.com/$upstream.git" "$buildroot/upstream"
git -C "$buildroot/upstream" checkout --detach "$commit"
test "$(git -C "$buildroot/upstream" rev-parse HEAD)" = "$commit"

mkdir "$buildroot/SOURCES"
curl --fail --silent --show-error --location --retry 3 \
    "https://codeload.github.com/$upstream/tar.gz/$commit" \
    --output "$buildroot/SOURCES/$archive"
printf '%s  %s\n' "$archive_sha256" "$buildroot/SOURCES/$archive" | sha256sum --check
mkdir "$buildroot/archive"
tar -xf "$buildroot/SOURCES/$archive" -C "$buildroot/archive"
diff -qr --exclude=.git "$buildroot/upstream" "$buildroot/archive/${archive%.tar.gz}"

install -m 0644 packaging/95-cs9711-rpm.conf "$buildroot/SOURCES/"
rpmbuild -ba --define "_topdir $buildroot" source/fprintd-cs9711.spec

binary=("$buildroot"/RPMS/x86_64/fprintd-cs9711-1*.rpm)
source_rpm=("$buildroot"/SRPMS/fprintd-cs9711-*.src.rpm)
test "${#binary[@]}" = 1
test "${#source_rpm[@]}" = 1
rpm -qpl "${binary[0]}"
rpm -qpR "${binary[0]}" | tee "$buildroot/requires"
grep -Fx 'libopencv_core.so.413()(64bit)' "$buildroot/requires"
grep -Fx 'libopencv_features2d.so.413()(64bit)' "$buildroot/requires"
if grep -E '(-devel|^meson|^gcc|^ninja|^cmake|^pkgconf)' "$buildroot/requires"; then
    exit 1
fi
rpm -qp --provides "${binary[0]}" > "$buildroot/provides"
if grep -F 'libfprint-2.so' "$buildroot/provides"; then
    exit 1
fi

rpmsign --define '_openpgp_sign gpg' --key-id "$fingerprint" --addsign "${binary[0]}" "${source_rpm[0]}"
rpm --root "$buildroot" --import "$public_key"
rpm --root "$buildroot" --checksig "${binary[0]}" "${source_rpm[0]}"

install -Dm0644 "${binary[0]}" "site/fedora/45/x86_64/Packages/${binary[0]##*/}"
install -Dm0644 "${source_rpm[0]}" "site/source/${source_rpm[0]##*/}"
install -m0644 source/fprintd-cs9711.spec site/source/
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
