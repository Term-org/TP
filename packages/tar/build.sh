TP_PKG_HOMEPAGE=https://www.gnu.org/software/tar/
TP_PKG_DESCRIPTION="The GNU tar archiver"
TP_PKG_LICENSE="GPL-3.0-or-later"
TP_PKG_LICENSE_FILES="COPYING"
TP_PKG_VERSION=1.35
TP_PKG_SRCURL="https://ftp.gnu.org/gnu/tar/tar-${TP_PKG_VERSION}.tar.xz"
TP_PKG_SRCURL_MIRRORS="https://ftpmirror.gnu.org/gnu/tar/tar-${TP_PKG_VERSION}.tar.xz"
TP_PKG_SHA256=

tp_step_configure() {
	local extra=""
	if [ "$TP_ARCH" = arm ]; then
		# time_t has 32 bits here, so the test for dates after 2038 cannot pass.
		extra="--disable-year2038"
	fi

	# glob() does not exist below API 28, see glob-shim.h. The library is made first because the
	# tests of configure link with it too.
	"$CC" $CFLAGS -I"$TP_RECIPE_DIR" -c "$TP_RECIPE_DIR/glob-shim.c" -o glob-shim.o
	"$AR" rcs libglobshim.a glob-shim.o
	cp "$TP_RECIPE_DIR/glob-shim.h" glob-shim.h
	export CPPFLAGS="$CPPFLAGS -include $PWD/glob-shim.h"
	export LDFLAGS="$LDFLAGS -L$PWD"
	export LIBS="${LIBS:-} -lglobshim"

	# shellcheck disable=SC2086
	./configure \
		--host="$TP_HOST" --prefix="$TP_PREFIX" --disable-nls \
		--without-selinux --without-posix-acls --without-xattrs $extra
}

# The manual is not built: it needs tools that are not worth installing here.
tp_step_make() {
	make -j"$(nproc)" -C gnu
	make -j"$(nproc)" -C lib
	make -j"$(nproc)" -C src
}

tp_step_install() {
	make -C src install DESTDIR="$TP_STAGE"
}