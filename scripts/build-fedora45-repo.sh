#!/usr/bin/env bash
set -euo pipefail

commit=02b285c9703c38d308fbe47a3c566ef1e7f883ca
upstream=syshlted/libfprint-Chipsailing-CS9711
archive="libfprint-Chipsailing-CS9711-$commit.tar.gz"
archive_sha256=4fb8b7eaa9f22fbc264d8d95aca7745b8c21facd4a0d88bc0701503c0506c9ae
test "$(rpm -E '%{fedora}')" = 45
test "$(uname -m)" = x86_64

buildroot=$(mktemp -d)
trap 'rm -rf -- "$buildroot"' EXIT
shopt -s nullglob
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

install -m 0644 packaging/95-cs9711-rpm.conf packaging/opencv-modules.patch \
    packaging/fprintd_cs9711.cil "$buildroot/SOURCES/"
spec="$buildroot/fprintd-cs9711.spec"
cp source/fprintd-cs9711.spec "$spec"
if [[ -n ${GITHUB_RUN_NUMBER:-} ]]; then
    [[ $GITHUB_RUN_NUMBER =~ ^[0-9]+$ && ${GITHUB_RUN_ATTEMPT:-} =~ ^[0-9]+$ ]]
    sed -i "s/%{?ci_release}/.$GITHUB_RUN_NUMBER.$GITHUB_RUN_ATTEMPT/" "$spec"
fi
rpmbuild -ba --define "_topdir $buildroot" "$spec"

binary=("$buildroot"/RPMS/x86_64/fprintd-cs9711-[0-9]*.rpm)
source_rpm=("$buildroot"/SRPMS/fprintd-cs9711-*.src.rpm)
test "${#binary[@]}" = 1
test "${#source_rpm[@]}" = 1
rpm -qpl "${binary[0]}"
rpm -qpR "${binary[0]}" | tee "$buildroot/requires"
grep -Fx 'libopencv_core.so.413()(64bit)' "$buildroot/requires"
grep -Fx 'libopencv_features2d.so.413()(64bit)' "$buildroot/requires"
if grep -E '(libopencv_stitching|libopencv_calib3d|-devel|^meson|^gcc|^ninja|^cmake|^pkgconf)' "$buildroot/requires"; then
    exit 1
fi
rpm -qp --provides "${binary[0]}" > "$buildroot/provides"
if grep -F 'libfprint-2.so' "$buildroot/provides"; then
    exit 1
fi

install -Dm0644 "${binary[0]}" "unsigned/binary/${binary[0]##*/}"
install -Dm0644 "${source_rpm[0]}" "unsigned/source/${source_rpm[0]##*/}"
install -m0644 "$spec" unsigned/source/
