TP_PKG_HOMEPAGE=https://sourceware.org/bzip2/
TP_PKG_DESCRIPTION="High-quality block-sorting file compressor"
TP_PKG_LICENSE="bzip2-1.0.6"
TP_PKG_LICENSE_FILES="LICENSE"
TP_PKG_VERSION=1.0.8
TP_PKG_SRCURL="https://sourceware.org/pub/bzip2/bzip2-${TP_PKG_VERSION}.tar.gz"
TP_PKG_SRCURL_MIRRORS="https://distfiles.alpinelinux.org/distfiles/v3.20/bzip2-${TP_PKG_VERSION}.tar.gz https://distfiles.alpinelinux.org/distfiles/v3.19/bzip2-${TP_PKG_VERSION}.tar.gz"
TP_PKG_SHA256=ab5a03176ee106d3f0fa90e381da478ddae405918153cca248e682cd0c4a2269

tp_step_configure() {
	:
}

# "make all" would also run the test, which cannot run when cross compiling.
tp_step_make() {
	make libbz2.a bzip2 bzip2recover \
		CC="$CC" AR="$AR" RANLIB="$RANLIB" \
		CFLAGS="$CFLAGS -D_FILE_OFFSET_BITS=64"
}

# The Makefile installs symbolic links that point into the staging folder, so install by hand.
tp_step_install() {
	local bin="$TP_STAGE$TP_PREFIX/bin" lib="$TP_STAGE$TP_PREFIX/lib" inc="$TP_STAGE$TP_PREFIX/include"
	install -d "$bin" "$lib" "$inc"
	install -m755 bzip2 bzip2recover "$bin/"
	ln -s bzip2 "$bin/bunzip2"
	ln -s bzip2 "$bin/bzcat"
	install -m755 bzgrep bzmore bzdiff "$bin/"
	ln -s bzgrep "$bin/bzegrep"
	ln -s bzgrep "$bin/bzfgrep"
	ln -s bzmore "$bin/bzless"
	ln -s bzdiff "$bin/bzcmp"
	install -m644 libbz2.a "$lib/"
	install -m644 bzlib.h "$inc/"
}