TP_PKG_HOMEPAGE=https://www.gnu.org/software/coreutils/
TP_PKG_DESCRIPTION="The GNU core utilities: ls, cp, mv, cat, sort and the other basic tools"
TP_PKG_LICENSE="GPL-3.0-or-later"
TP_PKG_LICENSE_FILES="COPYING"
TP_PKG_VERSION=9.4
TP_PKG_SRCURL="https://ftp.gnu.org/gnu/coreutils/coreutils-${TP_PKG_VERSION}.tar.xz"
TP_PKG_SRCURL_MIRRORS="https://ftpmirror.gnu.org/gnu/coreutils/coreutils-${TP_PKG_VERSION}.tar.xz"
TP_PKG_SHA256=ea613a4cf44612326e917201bbbcdfbd301de21ffc3b59b6e5c07e040b275e52

# These programs need the login records or a preload library that Android does not have.
tp_step_configure() {
	./configure \
		--host="$TP_HOST" --prefix="$TP_PREFIX" --disable-nls --disable-acl --disable-xattr \
		--without-selinux --without-gmp \
		--enable-no-install-program=stdbuf,pinky,who,users,uptime,kill
}

# The manual pages are made with help2man, which would have to run the Android programs.
# Building only lib and src avoids that.
tp_step_make() {
	make -j"$(nproc)" -C lib
	make -j"$(nproc)" -C src
}

tp_step_install() {
	make -C src install DESTDIR="$TP_STAGE"
}