TP_PKG_HOMEPAGE=https://www.gnu.org/software/coreutils/
TP_PKG_DESCRIPTION="The GNU core utilities: ls, cp, mv, cat, sort and the other basic tools"
TP_PKG_LICENSE="GPL-3.0-or-later"
TP_PKG_LICENSE_FILES="COPYING"
TP_PKG_VERSION=9.4
TP_PKG_SRCURL="https://ftp.gnu.org/gnu/coreutils/coreutils-${TP_PKG_VERSION}.tar.xz"
TP_PKG_SRCURL_MIRRORS="https://ftpmirror.gnu.org/gnu/coreutils/coreutils-${TP_PKG_VERSION}.tar.xz"
TP_PKG_SHA256=

# These programs need the login records or a preload library that Android does not have.
tp_step_configure() {
	local extra=""
	if [ "$TP_ARCH" = arm ]; then
		# time_t has 32 bits here, so the test for dates after 2038 cannot pass.
		extra="--disable-year2038"
	fi
	# shellcheck disable=SC2086
	./configure \
		--host="$TP_HOST" --prefix="$TP_PREFIX" --disable-nls --disable-acl --disable-xattr \
		--without-selinux --without-libgmp $extra \
		--enable-no-install-program=stdbuf,pinky,who,users,uptime,kill
}

# coreutils has one Makefile for everything. "make all" would also make the manual pages with
# help2man, which would have to run the Android programs. Building and installing only the
# programs avoids that.
tp_step_make() {
	make -j"$(nproc)" install-binPROGRAMS DESTDIR="$TP_STAGE"
}

# Done by the step above.
tp_step_install() {
	:
}