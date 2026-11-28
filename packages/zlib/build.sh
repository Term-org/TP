TP_PKG_HOMEPAGE=https://zlib.net/
TP_PKG_DESCRIPTION="Compression library implementing the deflate compression method"
TP_PKG_LICENSE="Zlib"
TP_PKG_LICENSE_FILES="README"
TP_PKG_VERSION=1.3.1
TP_PKG_SRCURL="https://zlib.net/fossils/zlib-${TP_PKG_VERSION}.tar.gz"
TP_PKG_SHA256=02dd159783677a749c04adbdd02b55b8a2bcc7e054f51b76b549199a916ad584

# zlib has its own configure script; it takes the compiler from the environment.
tp_step_configure() {
	./configure --prefix="$TP_PREFIX"
}