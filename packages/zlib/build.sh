TP_PKG_HOMEPAGE=https://zlib.net/
TP_PKG_DESCRIPTION="Compression library implementing the deflate compression method"
TP_PKG_LICENSE="Zlib"
TP_PKG_LICENSE_FILES="README"
TP_PKG_VERSION=1.3.1
TP_PKG_SRCURL="https://github.com/madler/zlib/releases/download/v${TP_PKG_VERSION}/zlib-${TP_PKG_VERSION}.tar.gz"
TP_PKG_SRCURL_MIRRORS="https://distfiles.alpinelinux.org/distfiles/v3.20/zlib-${TP_PKG_VERSION}.tar.gz https://distfiles.alpinelinux.org/distfiles/v3.19/zlib-${TP_PKG_VERSION}.tar.gz"
TP_PKG_SHA256=9a93b2b7dfdac77ceba5a558a580e74667dd6fede4585b91eefb60f03b72df23

# zlib has its own configure script; it takes the compiler from the environment.
tp_step_configure() {
	./configure --prefix="$TP_PREFIX"
}