TP_PKG_HOMEPAGE=https://www.openssl.org/
TP_PKG_DESCRIPTION="Toolkit for TLS and general purpose cryptography"
TP_PKG_LICENSE="Apache-2.0"
TP_PKG_LICENSE_FILES="LICENSE.txt"
TP_PKG_VERSION=3.5.0
TP_PKG_SRCURL="https://github.com/openssl/openssl/releases/download/openssl-${TP_PKG_VERSION}/openssl-${TP_PKG_VERSION}.tar.gz"
TP_PKG_SRCURL_MIRRORS="https://www.openssl.org/source/openssl-${TP_PKG_VERSION}.tar.gz"
TP_PKG_SHA256=344d0a79f1a9b08029b0744e2cc401a43f9c90acd1044d09a530b4885a8e9fc0
TP_PKG_DEPENDS="zlib"
TP_PKG_BUILD_DEPENDS="zlib"

# OpenSSL has its own configure script with targets for Android. It finds the compiler through
# ANDROID_NDK_ROOT and the PATH, and the level of the Android API through the -D option.
tp_step_configure() {
	export ANDROID_NDK_ROOT="$TP_NDK"
	export PATH="$TP_TOOLCHAIN/bin:$PATH"
	local target
	case "$TP_ARCH" in
		aarch64) target=android-arm64 ;;
		arm) target=android-arm ;;
		x86_64) target=android-x86_64 ;;
		*)
			echo "openssl: unsupported architecture: $TP_ARCH" >&2
			return 1
			;;
	esac
	./Configure "$target" "-D__ANDROID_API__=$TP_API" \
		--prefix="$TP_PREFIX" --openssldir="$TP_PREFIX/etc/tls" --libdir=lib \
		shared no-tests no-ssl3 no-comp no-legacy \
		"-Wl,-rpath,$TP_PREFIX/lib"
}

# build_sw builds the libraries and the openssl program, without the manual pages.
tp_step_make() {
	make -j"$(nproc)" build_sw
}

tp_step_install() {
	make install_sw install_ssldirs DESTDIR="$TP_STAGE"
	# Perl scripts: Android has no perl in the base system.
	rm -f "$TP_STAGE$TP_PREFIX/bin/c_rehash"
	rm -rf "$TP_STAGE$TP_PREFIX/etc/tls/misc"
}