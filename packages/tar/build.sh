TP_PKG_HOMEPAGE=https://www.gnu.org/software/tar/
TP_PKG_DESCRIPTION="The GNU tar archiver"
TP_PKG_LICENSE="GPL-3.0-or-later"
TP_PKG_LICENSE_FILES="COPYING"
TP_PKG_VERSION=1.35
TP_PKG_SRCURL="https://ftp.gnu.org/gnu/tar/tar-${TP_PKG_VERSION}.tar.xz"
TP_PKG_SRCURL_MIRRORS="https://ftpmirror.gnu.org/gnu/tar/tar-${TP_PKG_VERSION}.tar.xz"
TP_PKG_SHA256=4d62ff37342ec7aed748535323930c7cf94acf71c3591882b26a7ea50f3edc16

tp_step_configure() {
	./configure \
		--host="$TP_HOST" --prefix="$TP_PREFIX" --disable-nls \
		--without-selinux --without-posix-acls --without-xattrs
}

# Same reason as coreutils: skip the documentation.
tp_step_make() {
	make -j"$(nproc)" -C gnu
	make -j"$(nproc)" -C lib
	make -j"$(nproc)" -C src
}

tp_step_install() {
	make -C src install DESTDIR="$TP_STAGE"
}