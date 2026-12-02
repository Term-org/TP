TP_PKG_HOMEPAGE=https://curl.se/
TP_PKG_DESCRIPTION="Command line tool and library for transferring data with URLs"
TP_PKG_LICENSE="curl"
TP_PKG_LICENSE_FILES="COPYING"
TP_PKG_VERSION=8.11.1
TP_PKG_SRCURL="https://github.com/curl/curl/releases/download/curl-${TP_PKG_VERSION//./_}/curl-${TP_PKG_VERSION}.tar.xz"
TP_PKG_SRCURL_MIRRORS="https://curl.se/download/curl-${TP_PKG_VERSION}.tar.xz"
TP_PKG_SHA256=c7ca7db48b0909743eaef34250da02c19bc61d4f1dcedd6603f109409536ab56
TP_PKG_DEPENDS="openssl, zlib, ca-certificates"
TP_PKG_BUILD_DEPENDS="openssl, zlib"

tp_step_configure() {
	./configure \
		--host="$TP_HOST" --prefix="$TP_PREFIX" \
		--with-openssl="$TP_DEPS$TP_PREFIX" --with-zlib="$TP_DEPS$TP_PREFIX" \
		--with-ca-bundle="$TP_PREFIX/etc/tls/cert.pem" \
		--without-libpsl --without-libidn2 --without-nghttp2 --without-nghttp3 --without-ngtcp2 \
		--without-brotli --without-zstd --without-librtmp --without-libssh2 --without-libssh \
		--disable-ldap --disable-ldaps --disable-rtsp --disable-dict --disable-telnet --disable-tftp \
		--disable-pop3 --disable-imap --disable-smtp --disable-gopher --disable-smb --disable-mqtt \
		--disable-manual
}