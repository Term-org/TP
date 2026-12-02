TP_PKG_HOMEPAGE=https://www.gnu.org/software/wget/
TP_PKG_DESCRIPTION="Network downloader for http, https and ftp"
TP_PKG_LICENSE="GPL-3.0-or-later"
TP_PKG_LICENSE_FILES="COPYING"
TP_PKG_VERSION=1.24.5
TP_PKG_SRCURL="https://ftp.gnu.org/gnu/wget/wget-${TP_PKG_VERSION}.tar.gz"
TP_PKG_SRCURL_MIRRORS="https://ftpmirror.gnu.org/gnu/wget/wget-${TP_PKG_VERSION}.tar.gz"
TP_PKG_SHA256=fa2dc35bab5184ecbc46a9ef83def2aaaa3f4c9f3c97d4bd19dcb07d4da637de
TP_PKG_DEPENDS="openssl, zlib, ca-certificates"
TP_PKG_BUILD_DEPENDS="openssl, zlib"

tp_step_configure() {
	./configure \
		--host="$TP_HOST" --prefix="$TP_PREFIX" --disable-nls \
		--with-ssl=openssl --with-zlib --disable-iri --disable-pcre --disable-pcre2 \
		--without-libpsl --without-libuuid --without-metalink --without-cares
}

# Only the program is built: the manual pages need tools that are not worth installing here.
tp_step_make() {
	make -j"$(nproc)" -C lib
	make -j"$(nproc)" -C src
}

tp_step_install() {
	make -C src install DESTDIR="$TP_STAGE"
	install -d "$TP_STAGE$TP_PREFIX/etc"
	printf 'ca_certificate = %s/etc/tls/cert.pem\n' "$TP_PREFIX" > "$TP_STAGE$TP_PREFIX/etc/wgetrc"
}