TP_PKG_HOMEPAGE=https://invisible-island.net/ncurses/
TP_PKG_DESCRIPTION="Library and tools for text-mode user interfaces, with the terminfo database"
TP_PKG_LICENSE="X11"
TP_PKG_LICENSE_FILES="COPYING"
TP_PKG_VERSION=6.4
TP_PKG_SRCURL="https://ftp.gnu.org/gnu/ncurses/ncurses-${TP_PKG_VERSION}.tar.gz"
TP_PKG_SRCURL_MIRRORS="https://invisible-mirror.net/archives/ncurses/ncurses-${TP_PKG_VERSION}.tar.gz"
TP_PKG_SHA256=6931283d9ac87c5073f30b6290c4c75f21632bb4fc3603ac8100812bed248159

# The terminfo database is compiled with tic during "make install"; that must be the tic of the
# build machine, because the one that is built here is an Android program.
tp_step_configure() {
	./configure \
		--host="$TP_HOST" --prefix="$TP_PREFIX" \
		--with-shared --without-debug --without-ada --without-cxx-binding \
		--without-manpages --without-tests --without-gpm \
		--enable-widec --enable-pc-files --enable-overwrite --disable-stripping \
		--with-pkg-config-libdir="$TP_PREFIX/lib/pkgconfig" \
		--with-terminfo-dirs="$TP_PREFIX/share/terminfo" \
		--with-default-terminfo-dir="$TP_PREFIX/share/terminfo" \
		--with-build-cc=gcc \
		--with-tic-path=/usr/bin/tic --with-infocmp-path=/usr/bin/infocmp
}

# Programs ask for -lncurses and -ltinfo; the wide library serves all of them.
tp_step_install() {
	make install DESTDIR="$TP_STAGE"
	local lib="$TP_STAGE$TP_PREFIX/lib"
	ln -sf libncursesw.so "$lib/libncurses.so"
	ln -sf libncursesw.so "$lib/libcurses.so"
	ln -sf libncursesw.so "$lib/libtinfo.so"
}