%global commit 02b285c9703c38d308fbe47a3c566ef1e7f883ca
%global source_sha256 4fb8b7eaa9f22fbc264d8d95aca7745b8c21facd4a0d88bc0701503c0506c9ae
%global private_libdir %{_libdir}/%{name}
%global dropin_dir %{_unitdir}/fprintd.service.d
%global selinux_module fprintd_cs9711
%global selinux_dir %{_datadir}/selinux/packages/targeted
%global selinux_file %{selinux_dir}/%{selinux_module}.cil
%global __provides_exclude_from ^%{private_libdir}/.*$

Name:           fprintd-cs9711
Version:        1.94.10
Release:        2%{?ci_release}.20261211git02b285c%{?dist}
Summary:        Private libfprint for fprintd with Chipsailing CS9711 support
License:        LGPL-2.1-or-later
URL:            https://github.com/syshlted/libfprint-Chipsailing-CS9711
Source0:        https://codeload.github.com/syshlted/libfprint-Chipsailing-CS9711/tar.gz/%{commit}#/libfprint-Chipsailing-CS9711-%{commit}.tar.gz
Source1:        95-cs9711-rpm.conf
Source2:        %{selinux_module}.cil
Patch0:         opencv-modules.patch
ExclusiveArch:  x86_64
BuildRequires:  meson ninja-build gcc gcc-c++ cmake pkgconf-pkg-config
BuildRequires:  glib2-devel libgusb-devel pixman-devel openssl-devel libgudev-devel
BuildRequires:  opencv-devel doctest-devel systemd-rpm-macros
Requires:       fprintd%{?_isa}
Requires(post): policycoreutils, libselinux-utils
Requires(postun): policycoreutils, libselinux-utils

%description
Private libfprint for the Fedora fprintd service with support for the
Chipsailing CS9711 USB fingerprint reader (2541:0236).

%prep
echo '%{source_sha256}  %{SOURCE0}' | sha256sum --check
%autosetup -p1 -n libfprint-Chipsailing-CS9711-%{commit}
sed -i -E 's/^(#define CS9711_DEFAULT_RESET_SLEEP[[:space:]]+)250$/\1500/' libfprint/drivers/cs9711/cs9711.c
grep -Ex '#define CS9711_DEFAULT_RESET_SLEEP[[:space:]]+500' libfprint/drivers/cs9711/cs9711.c

%build
%meson -Ddrivers=default -Ddoc=false -Dintrospection=false -Dinstalled-tests=false -Dudev_rules=disabled -Dudev_hwdb=disabled
ninja -C %{_vpath_builddir} libfprint/libfprint-2.so.2.0.0

%install
install -Dpm0755 %{_vpath_builddir}/libfprint/libfprint-2.so.2.0.0 "%{buildroot}%{private_libdir}/libfprint-2.so.2.0.0"
ln -s libfprint-2.so.2.0.0 "%{buildroot}%{private_libdir}/libfprint-2.so.2"
install -Dpm0644 %{SOURCE1} "%{buildroot}%{dropin_dir}/95-cs9711-rpm.conf"

install -Dpm0644 %{SOURCE2} "%{buildroot}%{selinux_file}"

%post
if [ -d "%{_sharedstatedir}/selinux/targeted/active/modules" ]; then
    %{_sbindir}/semodule -n -s targeted -X 200 -i "%{selinux_file}" || exit $?
    if %{_sbindir}/selinuxenabled && [ -f /etc/selinux/config ]; then
        . /etc/selinux/config
        if [ "$SELINUXTYPE" = targeted ]; then
            %{_sbindir}/semodule -s targeted -R
        fi
    fi
fi

%postun
if [ "$1" -eq 0 ] && [ -d "%{_sharedstatedir}/selinux/targeted/active/modules" ]; then
    %{_sbindir}/semodule -n -s targeted -X 200 -r %{selinux_module} || exit $?
    if %{_sbindir}/selinuxenabled && [ -f /etc/selinux/config ]; then
        . /etc/selinux/config
        if [ "$SELINUXTYPE" = targeted ]; then
            %{_sbindir}/semodule -s targeted -R
        fi
    fi
fi

%files
%license COPYING
%dir %{private_libdir}
%{private_libdir}/libfprint-2.so.2
%{private_libdir}/libfprint-2.so.2.0.0
%dir %{dropin_dir}
%{dropin_dir}/95-cs9711-rpm.conf
%{selinux_file}

%changelog
* Sat Dec 19 2026 Codex <codex@openai.com> - 1.94.10-2
- Suppress the SELinux audit event from the oneTBB huge-page probe.

* Fri Dec 11 2026 Codex <codex@openai.com> - 1.94.10-2
- Link only the OpenCV modules used by SIGFM.
- Set the CS9711 reset delay to 500 ms.

* Fri Dec 11 2026 Codex <codex@openai.com> - 1.94.10-1.20261211git02b285c
- Package the unmodified CS9711 build as a private fprintd library.
